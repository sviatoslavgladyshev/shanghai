import { resolveBusinessInvitationSender } from "../../config.js";
import { emailService, type EmailSendResult } from "../../mail/email-service.js";
import { renderBusinessInvitationTemplate } from "../../mail/templates/business-team-invitation.js";

export type TeamInvitationMessage = {
  to: string;
  inviterName: string;
  businessName: string;
  role: "owner" | "admin" | "manager" | "staff" | "viewer";
  expiresAt: Date;
  acceptanceUrl: string;
  firstName?: string;
  personalMessage?: string;
};

export interface TeamInvitationMailer {
  send(message: TeamInvitationMessage): Promise<EmailSendResult>;
}

class SharedTeamInvitationMailer implements TeamInvitationMailer {
  async send(message: TeamInvitationMessage): Promise<EmailSendResult> {
    const fromEmail = resolveBusinessInvitationSender();
    const template = renderBusinessInvitationTemplate(message);
    return emailService.send({
      fromEmail,
      toEmail: message.to,
      subject: template.subject,
      html: template.html,
      text: template.text,
      workflow: "business_invitation",
    });
  }
}

export const teamInvitationMailer: TeamInvitationMailer =
  new SharedTeamInvitationMailer();
