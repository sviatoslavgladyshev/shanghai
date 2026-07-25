import type { PlatformAdminInvitationMessage } from "../../modules/platform-admin/invitation-mailer.js";

const roleDescription: Record<PlatformAdminInvitationMessage["role"], string> = {
  reviewer: "Read-only visibility into platform data and moderation state.",
  support: "Operational support access for approved user and business assistance actions.",
  super_admin: "Full platform-administration rights including admin lifecycle management."
};

export function renderPlatformAdminInvitationTemplate(message: PlatformAdminInvitationMessage) {
  const subject = `Ateno platform invitation: ${message.role}`;
  const inviterLine = message.inviterEmail ? `<p><strong>Invited by:</strong> ${message.inviterEmail}</p>` : "";
  const roleText = roleDescription[message.role];
  const expires = message.expiresAt.toUTCString();

  const html = [
    "<div style=\"font-family:Segoe UI,Helvetica,Arial,sans-serif;line-height:1.55;color:#0f2a2e;max-width:640px\">",
    "<h2 style=\"margin:0 0 12px;color:#125f6a\">Ateno Platform Administrator Invitation</h2>",
    `<p>You were invited to help manage the Ateno platform as <strong>${message.role}</strong>.</p>`,
    `<p><strong>Role access:</strong> ${roleText}</p>`,
    inviterLine,
    `<p><strong>Expires:</strong> ${expires}</p>`,
    `<p><a href=\"${message.acceptanceUrl}\" style=\"display:inline-block;padding:10px 16px;border-radius:8px;background:#12706c;color:#ffffff;text-decoration:none\">Accept invitation</a></p>`,
    "<p>This invitation link is single-use and should not be forwarded.</p>",
    "<p>If you did not expect this invitation, contact Ateno support.</p>",
    "</div>"
  ].join("");

  const text = [
    "Ateno Platform Administrator Invitation",
    "",
    `Assigned role: ${message.role}`,
    `Role access: ${roleText}`,
    message.inviterEmail ? `Invited by: ${message.inviterEmail}` : "",
    `Expires: ${expires}`,
    "",
    `Accept invitation: ${message.acceptanceUrl}`,
    "",
    "Security note: this link is single-use and should not be forwarded."
  ].filter(Boolean).join("\n");

  return { subject, html, text };
}
