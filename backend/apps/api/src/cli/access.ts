import { randomUUID } from "node:crypto";
import { CognitoIdentityProviderClient,ListUsersCommand } from "@aws-sdk/client-cognito-identity-provider";
import { config } from "../config.js";
import { inTransaction,pool } from "../database/pool.js";

function argument(name:string){
 const index=process.argv.indexOf(`--${name}`);return index<0?undefined:process.argv[index+1];
}
async function cognitoUser(email:string){
 if(!config.COGNITO_USER_POOL_ID)throw new Error("COGNITO_USER_POOL_ID is required.");
 const client=new CognitoIdentityProviderClient({region:config.S3_REGION});
 const result=await client.send(new ListUsersCommand({UserPoolId:config.COGNITO_USER_POOL_ID,
   Filter:`email = "${email.replaceAll('"','\\"')}"`,Limit:2}));
 if(result.Users?.length!==1)throw new Error("Exactly one Cognito user must match the supplied email.");
 const user=result.Users![0]!;const sub=user.Attributes?.find(x=>x.Name==="sub")?.Value;
 if(!sub)throw new Error("The Cognito user has no sub.");
 return {sub,email:user.Attributes?.find(x=>x.Name==="email")?.Value??email,
   displayName:user.Attributes?.find(x=>x.Name==="name")?.Value??email};
}
const command=process.argv[2];const email=argument("email")?.trim().toLowerCase();
if(!email)throw new Error("--email is required.");
const user=await cognitoUser(email);
await inTransaction(async client=>{
 await client.query(`INSERT INTO users(id,email,display_name,status)
  VALUES($1,$2,$3,'ACTIVE') ON CONFLICT(id) DO UPDATE SET email=excluded.email`,
  [user.sub,user.email,user.displayName]);
 if(command==="admin:grant"){
  const role=argument("role");
  if(!["super_admin","support","reviewer"].includes(role??""))throw new Error("Invalid platform admin role.");
  await client.query(`INSERT INTO platform_admins(user_sub,role,status,created_by_sub)
    VALUES($1,$2,'active',$1) ON CONFLICT(user_sub) DO UPDATE SET role=excluded.role,status='active'`,
    [user.sub,role]);
  await client.query(`INSERT INTO platform_audit_events(actor_sub,actor_type,target_user_sub,
    action,reason,request_id) VALUES($1,'bootstrap_cli',$1,'platform_admin.granted',
    'Explicit administrator bootstrap', $2)`,[user.sub,randomUUID()]);
 }else if(command==="business:add-member"){
  const businessId=argument("business-id"),role=argument("role");
  if(!businessId)throw new Error("--business-id is required.");
  if(!["owner","admin","manager","staff","viewer"].includes(role??""))throw new Error("Invalid business role.");
  const exists=await client.query("SELECT 1 FROM businesses WHERE id=$1 FOR UPDATE",[businessId]);
  if(!exists.rowCount)throw new Error("Business does not exist.");
  const legacy=role==="owner"?"BUSINESS_OWNER":role==="admin"||role==="manager"?"BUSINESS_MANAGER":"BUSINESS_MEMBER";
  await client.query(`INSERT INTO business_memberships(
    business_id,user_id,role,invitation_state,business_role,status)
    VALUES($1,$2,$3,'ACCEPTED',$4,'active')
    ON CONFLICT(business_id,user_id) DO UPDATE SET role=excluded.role,
    business_role=excluded.business_role,status='active',invitation_state='ACCEPTED',updated_at=now()`,
    [businessId,user.sub,legacy,role]);
  await client.query(`INSERT INTO platform_audit_events(actor_sub,actor_type,business_id,
    target_user_sub,action,reason,request_id) VALUES($1,'bootstrap_cli',$2,$1,
    'business.member_bootstrapped','Explicit seed/support assignment',$3)`,
    [user.sub,businessId,randomUUID()]);
 }else throw new Error("Unknown access command.");
});
await pool.end();
console.log(`${command} completed for Cognito sub ${user.sub}.`);
