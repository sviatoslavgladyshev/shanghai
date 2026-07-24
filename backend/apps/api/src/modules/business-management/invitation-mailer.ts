export type TeamInvitationMessage={
  to:string;inviterName:string;businessName:string;role:string;expiresAt:Date;
  acceptanceUrl:string;personalMessage?:string;
};
export interface TeamInvitationMailer{send(message:TeamInvitationMessage):Promise<void>}
class DevelopmentInvitationMailer implements TeamInvitationMailer{
 async send(message:TeamInvitationMessage){
  // Deliberately omit the one-time URL/token from logs.
  console.info(JSON.stringify({event:"team_invitation_delivery",transport:"development",
    to:message.to,businessName:message.businessName,role:message.role,
    expiresAt:message.expiresAt.toISOString()}));
 }
}
class MissingProductionMailer implements TeamInvitationMailer{
 async send(){throw Object.assign(new Error("Production team invitation email transport is not configured."),
   {code:"INVITATION_EMAIL_NOT_CONFIGURED"});}
}
export const teamInvitationMailer:TeamInvitationMailer=
 process.env.NODE_ENV==="production"?new MissingProductionMailer():new DevelopmentInvitationMailer();
