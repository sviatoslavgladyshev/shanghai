import type { TeamInvitationMessage } from "../../modules/business-management/invitation-mailer.js";

const roleDescription: Record<TeamInvitationMessage["role"], string> = {
  owner: "Full ownership access including ownership transfer safeguards.",
  admin: "Manage business profile, members, and day-to-day operations.",
  manager: "Manage operations such as bookings, conversations, and offers.",
  staff: "Operational access for booking and communication workflows.",
  viewer: "Read-only visibility into business activity."
};

export function renderBusinessInvitationTemplate(message: TeamInvitationMessage) {
  const subject = `Ateno team invitation: ${message.businessName}`;
  const roleText = roleDescription[message.role] ?? "Business team access.";
  const expires = message.expiresAt.toUTCString();
  const personalMessage = message.personalMessage
    ? `<p><strong>Personal note:</strong> ${message.personalMessage}</p>`
    : "";

  const html = [
    "<div style=\"font-family:Segoe UI,Helvetica,Arial,sans-serif;line-height:1.55;color:#102a3d;max-width:640px\">",
    "<h2 style=\"margin:0 0 12px;color:#0f5f8a\">Ateno Business Team Invitation</h2>",
    `<p>You were invited to join <strong>${message.businessName}</strong> as <strong>${message.role}</strong>.</p>`,
    `<p><strong>Invited by:</strong> ${message.inviterName}</p>`,
    `<p><strong>Role access:</strong> ${roleText}</p>`,
    personalMessage,
    `<p><strong>Expires:</strong> ${expires}</p>`,
    `<p><a href=\"${message.acceptanceUrl}\" style=\"display:inline-block;padding:10px 16px;border-radius:8px;background:#11618b;color:#ffffff;text-decoration:none\">Accept invitation</a></p>`,
    "<p>This invitation link is single-use and should not be forwarded.</p>",
    "</div>"
  ].join("");

  const text = [
    "Ateno Business Team Invitation",
    "",
    `Business: ${message.businessName}`,
    `Assigned role: ${message.role}`,
    `Role access: ${roleText}`,
    `Invited by: ${message.inviterName}`,
    message.personalMessage ? `Personal note: ${message.personalMessage}` : "",
    `Expires: ${expires}`,
    "",
    `Accept invitation: ${message.acceptanceUrl}`,
    "",
    "Security note: this link is single-use and should not be forwarded."
  ].filter(Boolean).join("\n");

  return { subject, html, text };
}
