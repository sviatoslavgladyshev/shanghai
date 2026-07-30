import { resolvePlatformAdminInvitationSender } from "../../config.js";
import { emailService, type EmailSendResult } from "../../mail/email-service.js";
import { renderPlatformAdminInvitationTemplate } from "../../mail/templates/platform-admin-invitation.js";

export type PlatformAdminInvitationMessage = {
  to: string;
  inviterEmail?: string;
  role: "super_admin" | "support" | "reviewer";
  expiresAt: Date;
  acceptanceUrl: string;
  firstName?: string;
};

export interface PlatformAdminInvitationMailer {
  send(message: PlatformAdminInvitationMessage): Promise<EmailSendResult>;
}

class SharedPlatformAdminInvitationMailer implements PlatformAdminInvitationMailer {
  async send(message: PlatformAdminInvitationMessage): Promise<EmailSendResult> {
    const fromEmail = resolvePlatformAdminInvitationSender();
    const template = renderPlatformAdminInvitationTemplate(message);
    return emailService.send({
      fromEmail,
      toEmail: message.to,
      subject: template.subject,
      html: template.html,
      text: template.text,
      workflow: "platform_admin_invitation"
    });
  }
}

export const platformAdminInvitationMailer: PlatformAdminInvitationMailer =
  new SharedPlatformAdminInvitationMailer();
