import { PublishCommand, SNSClient } from "@aws-sdk/client-sns";
import { postgresPoolConfig } from "@ateno/database-config";
import pg from "pg";
import webpush from "web-push";

const pool=new pg.Pool(postgresPoolConfig(process.env,{max:5}));
const sns=new SNSClient({region:process.env.AWS_REGION??"ap-east-1"});
if(process.env.VAPID_SUBJECT&&process.env.VAPID_PUBLIC_KEY&&process.env.VAPID_PRIVATE_KEY)
  webpush.setVapidDetails(process.env.VAPID_SUBJECT,process.env.VAPID_PUBLIC_KEY,process.env.VAPID_PRIVATE_KEY);
let stopping=false;
process.on("SIGTERM",()=>{stopping=true;});
process.on("SIGINT",()=>{stopping=true;});

async function processBatch(){
  const client=await pool.connect();
  try{
    await client.query("BEGIN");
    const events=await client.query<any>(`SELECT e.*,n.id notification_id,n.title,n.body,n.data_json FROM notification_events e JOIN notifications n ON n.deduplication_key='notification:'||e.deduplication_key WHERE e.status IN ('PENDING','RETRY') AND e.next_attempt_at<=now() ORDER BY e.created_at FOR UPDATE OF e SKIP LOCKED LIMIT 25`);
    for(const e of events.rows){
      try{
        const preference=(await client.query<any>("SELECT * FROM notification_preferences WHERE user_id=$1 AND notification_type IN ($2,'*') ORDER BY notification_type=$2 DESC LIMIT 1",[e.recipient_id,e.event_type])).rows[0];
        const tokens=await client.query<any>("SELECT * FROM device_tokens WHERE user_id=$1 AND active",[e.recipient_id]);
        const subscriptions=await client.query<any>("SELECT * FROM web_push_subscriptions WHERE user_id=$1 AND active",[e.recipient_id]);
        let deliveryAttempts=0;
        for(const token of tokens.rows){
          // Android beta delivery is deliberately polling-only. Never imply
          // background delivery by publishing Android tokens through SNS.
          if(token.platform!=="IOS")continue;
          const allowed=preference?.ios_push_enabled!==false;
          if(!allowed||!String(token.token).startsWith("arn:aws:sns:"))continue;
          deliveryAttempts+=1;
          const d=await client.query<any>("INSERT INTO notification_deliveries(notification_id,channel,provider,device_token_id) VALUES($1,'IOS_PUSH','AWS_SNS',$2) ON CONFLICT DO NOTHING RETURNING id",[e.notification_id,token.id]);
          if(!d.rowCount)continue;
          try{
            const payload=JSON.stringify({aps:{alert:{title:e.title,body:e.body},sound:"default",badge:1},data:e.data_json});
            const result=await sns.send(new PublishCommand({
              TargetArn:token.token,MessageStructure:"json",
              Message:JSON.stringify({default:e.body,APNS:payload,APNS_SANDBOX:payload})
            }));
            await client.query("UPDATE notification_deliveries SET status='DELIVERED',attempt_count=1,last_attempt_at=now(),delivered_at=now(),provider_message_id=$2 WHERE id=$1",[d.rows[0].id,result.MessageId??null]);
          }catch(error:any){
            const invalid=["EndpointDisabledException","NotFoundException","InvalidParameterException"].includes(String(error?.name??""));
            await client.query("UPDATE notification_deliveries SET status=$2,attempt_count=1,last_attempt_at=now(),failed_at=now(),failure_code=$3,failure_reason=$4 WHERE id=$1",[d.rows[0].id,invalid?"PERMANENT_FAILURE":"RETRY",error?.name??"SNS_ERROR",String(error?.message??error).slice(0,1000)]);
            if(invalid)await client.query("UPDATE device_tokens SET active=false,updated_at=now() WHERE id=$1",[token.id]);
          }
        }
        if(preference?.web_push_enabled!==false&&process.env.VAPID_PRIVATE_KEY)for(const sub of subscriptions.rows){
          deliveryAttempts+=1;
          const d=await client.query<any>("INSERT INTO notification_deliveries(notification_id,channel,provider,web_push_subscription_id) VALUES($1,'WEB_PUSH','VAPID',$2) ON CONFLICT DO NOTHING RETURNING id",[e.notification_id,sub.id]);
          if(!d.rowCount)continue;
          try{
            const response=await webpush.sendNotification({endpoint:sub.endpoint,keys:{p256dh:sub.p256dh,auth:sub.auth}},JSON.stringify({title:e.title,body:e.body,data:e.data_json}));
            await client.query("UPDATE notification_deliveries SET status='DELIVERED',attempt_count=1,last_attempt_at=now(),delivered_at=now(),provider_message_id=$2 WHERE id=$1",[d.rows[0].id,String(response.statusCode)]);
          }catch(error:any){
            const invalid=[404,410].includes(error?.statusCode);
            await client.query("UPDATE notification_deliveries SET status=$2,attempt_count=1,last_attempt_at=now(),failed_at=now(),failure_code=$3,failure_reason=$4 WHERE id=$1",[d.rows[0].id,invalid?"PERMANENT_FAILURE":"RETRY",String(error?.statusCode??"WEB_PUSH_ERROR"),String(error?.message??error).slice(0,1000)]);
            if(invalid)await client.query("UPDATE web_push_subscriptions SET active=false,updated_at=now() WHERE id=$1",[sub.id]);
          }
        }
        if(deliveryAttempts===0){
          console.warn(JSON.stringify({
            level:"warn",
            service:"notification-worker",
            message:"notification_event_zero_deliveries",
            eventId:e.id,
            eventType:e.event_type,
            recipientId:e.recipient_id,
            iosTokens:tokens.rowCount,
            webPushSubscriptions:subscriptions.rowCount,
          }));
        }
        await client.query("UPDATE notification_events SET status='PROCESSED',processed_at=now(),attempt_count=attempt_count+1 WHERE id=$1",[e.id]);
      }catch(error:any){
        await client.query("UPDATE notification_events SET status='RETRY',attempt_count=attempt_count+1,next_attempt_at=now()+make_interval(secs=>least(3600,power(2,least(attempt_count,10))::int*15)),last_error=$2 WHERE id=$1",[e.id,String(error?.message??error).slice(0,1000)]);
      }
    }
    await client.query("COMMIT");return events.rowCount;
  }catch(error){await client.query("ROLLBACK");throw error;}finally{client.release();}
}
while(!stopping){
  try{if(!(await processBatch()))await new Promise(r=>setTimeout(r,3000));}
  catch(error){console.error(JSON.stringify({level:"error",service:"notification-worker",error:String(error)}));await new Promise(r=>setTimeout(r,5000));}
}
await pool.end();
