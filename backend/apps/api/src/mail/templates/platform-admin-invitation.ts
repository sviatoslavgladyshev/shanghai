import { config } from "../../config.js";
import type { PlatformAdminInvitationMessage } from "../../modules/platform-admin/invitation-mailer.js";
import {
  escapeHtml,
  greetingForName,
  renderAtenoEmailShell,
} from "./ateno-email-shell.js";

const roleDescription: Record<PlatformAdminInvitationMessage["role"], string> = {
  reviewer: "Read-only visibility into platform data and moderation state.",
  support: "Operational support access for approved user and business assistance actions.",
  super_admin: "Full platform-administration rights including admin lifecycle management.",
};

export function renderPlatformAdminInvitationTemplate(
  message: PlatformAdminInvitationMessage,
) {
  const subject = "You've been invited to Ateno Admin";
  const greeting = greetingForName(message.firstName);
  const roleText = roleDescription[message.role];
  const expires = message.expiresAt.toUTCString();
  const siteUrl = config.PLATFORM_ADMIN_PORTAL_URL.replace(/\/$/, "");
  const role = escapeHtml(message.role);
  const inviterLine = message.inviterEmail
    ? `<p style="margin:0 0 10px;font-size:15px;line-height:1.6;color:#1d1d1f;text-align:center;"><strong>Invited by:</strong> ${escapeHtml(message.inviterEmail)}</p>`
    : "";

  const html = renderAtenoEmailShell({
    title: "Admin invitation – Ateno",
    headline: "You were invited to Ateno Admin",
    body: `${escapeHtml(greeting)} You now have access to the Ateno platform admin console as <strong>${role}</strong>.`,
    bodyHtml: [
      `<p style="margin:0 0 10px;font-size:15px;line-height:1.6;color:#1d1d1f;text-align:center;"><strong>Role access:</strong> ${escapeHtml(roleText)}</p>`,
      inviterLine,
      `<p style="margin:0 0 14px;font-size:12px;line-height:1.6;color:#86868b;text-align:center;">Expires ${escapeHtml(expires)}. This invite is intended only for ${escapeHtml(message.to)}.</p>`,
    ].join(""),
    ctaUrl: message.acceptanceUrl,
    ctaLabel: "Accept invitation",
    footerNote: `Admin console: <a href="${escapeHtml(siteUrl)}" style="color:#0071e3;text-decoration:none;">${escapeHtml(siteUrl)}</a>`,
    siteUrl,
    badge: "Admin Invitation",
  });

  const text = [
    greeting,
    "",
    "You've been invited to Ateno Admin.",
    `Assigned role: ${message.role}`,
    `Role access: ${roleText}`,
    message.inviterEmail ? `Invited by: ${message.inviterEmail}` : "",
    `Expires: ${expires}`,
    "",
    `Accept invitation: ${message.acceptanceUrl}`,
    "",
    `Admin: ${siteUrl}`,
  ]
    .filter(Boolean)
    .join("\n");

  return { subject, html, text };
}
