import { SESv2Client, SendEmailCommand } from "@aws-sdk/client-sesv2";
import { config } from "../../config.js";

export type PlatformAdminInvitationMessage = {
  to: string;
  inviterEmail?: string;
  role: "super_admin" | "support" | "reviewer";
  expiresAt: Date;
  acceptanceUrl: string;
};

export interface PlatformAdminInvitationMailer {
  send(message: PlatformAdminInvitationMessage): Promise<void>;
}

const roleDescription: Record<PlatformAdminInvitationMessage["role"], string> = {
  reviewer: "read-only access to platform data",
  support: "review data and perform approved support/member-management actions",
  super_admin: "full platform administration, including administrator management"
};

class DevelopmentPlatformAdminInvitationMailer implements PlatformAdminInvitationMailer {
  async send(message: PlatformAdminInvitationMessage): Promise<void> {
    // Deliberately omit the one-time URL/token from logs.
    console.info(JSON.stringify({
      event: "platform_admin_invitation_delivery",
      transport: "development",
      to: message.to,
      role: message.role,
      expiresAt: message.expiresAt.toISOString()
    }));
  }
}

class SesPlatformAdminInvitationMailer implements PlatformAdminInvitationMailer {
  private readonly ses = new SESv2Client({ region: config.S3_REGION });

  async send(message: PlatformAdminInvitationMessage): Promise<void> {
    if (!config.PLATFORM_ADMIN_INVITE_FROM_EMAIL) {
      throw Object.assign(new Error("Platform-admin invitation sender is not configured."), {
        code: "INVITATION_EMAIL_NOT_CONFIGURED"
      });
    }
    const roleInfo = roleDescription[message.role];
    const inviter = message.inviterEmail ? `Invited by: ${message.inviterEmail}\n` : "";
    const subject = `Ateno platform-admin invitation (${message.role})`;
    const html = [
      "<div style=\"font-family:Arial,Helvetica,sans-serif;line-height:1.5;color:#132625\">",
      "<h2 style=\"margin:0 0 12px\">Ateno Platform Admin Invitation</h2>",
      `<p>You were invited to manage Ateno platform administration as <strong>${message.role}</strong>.</p>`,
      `<p><strong>Role permissions:</strong> ${roleInfo}.</p>`,
      message.inviterEmail ? `<p><strong>Invited by:</strong> ${message.inviterEmail}</p>` : "",
      `<p><strong>Expires at:</strong> ${message.expiresAt.toISOString()}</p>`,
      `<p><a href=\"${message.acceptanceUrl}\" style=\"display:inline-block;padding:10px 14px;background:#147d73;color:#fff;text-decoration:none;border-radius:8px\">Accept invitation</a></p>`,
      "<p>This link is single-use and will expire automatically for your security.</p>",
      "</div>"
    ].join("");
    const text = [
      "Ateno Platform Admin Invitation",
      "",
      `Assigned role: ${message.role}`,
      `Role permissions: ${roleInfo}`,
      inviter,
      `Expires at: ${message.expiresAt.toISOString()}`,
      "",
      `Accept invitation: ${message.acceptanceUrl}`,
      "",
      "Security note: this link is single-use and expires automatically."
    ].join("\n");

    await this.ses.send(new SendEmailCommand({
      FromEmailAddress: config.PLATFORM_ADMIN_INVITE_FROM_EMAIL,
      Destination: { ToAddresses: [message.to] },
      Content: {
        Simple: {
          Subject: { Data: subject, Charset: "UTF-8" },
          Body: {
            Html: { Data: html, Charset: "UTF-8" },
            Text: { Data: text, Charset: "UTF-8" }
          }
        }
      }
    }));
  }
}

class MissingProductionPlatformAdminMailer implements PlatformAdminInvitationMailer {
  async send(): Promise<void> {
    throw Object.assign(new Error("Production platform-admin invitation email transport is not configured."), {
      code: "INVITATION_EMAIL_NOT_CONFIGURED"
    });
  }
}

export const platformAdminInvitationMailer: PlatformAdminInvitationMailer =
  process.env.NODE_ENV === "production"
    ? (config.PLATFORM_ADMIN_INVITE_FROM_EMAIL
      ? new SesPlatformAdminInvitationMailer()
      : new MissingProductionPlatformAdminMailer())
    : new DevelopmentPlatformAdminInvitationMailer();
