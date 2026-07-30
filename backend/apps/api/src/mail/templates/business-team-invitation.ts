import { config } from "../../config.js";
import type { TeamInvitationMessage } from "../../modules/business-management/invitation-mailer.js";
import {
  escapeHtml,
  greetingForName,
  renderAtenoEmailShell,
} from "./ateno-email-shell.js";

const roleDescription: Record<TeamInvitationMessage["role"], string> = {
  owner: "Full ownership access including ownership transfer safeguards.",
  admin: "Manage business profile, members, and day-to-day operations.",
  manager: "Manage operations such as bookings, conversations, and offers.",
  staff: "Operational access for booking and communication workflows.",
  viewer: "Read-only visibility into business activity.",
};

export function renderBusinessInvitationTemplate(message: TeamInvitationMessage) {
  const subject = `You've been invited to ${message.businessName} on Ateno`;
  const greeting = greetingForName(message.firstName);
  const roleText = roleDescription[message.role] ?? "Business team access.";
  const expires = message.expiresAt.toUTCString();
  const siteUrl = config.BUSINESS_PORTAL_URL.replace(/\/$/, "");
  const businessName = escapeHtml(message.businessName);
  const inviterName = escapeHtml(message.inviterName);
  const role = escapeHtml(message.role);
  const personalNote = message.personalMessage?.trim()
    ? `<p style="margin:0 0 14px;font-size:15px;line-height:1.6;color:#1d1d1f;text-align:center;"><strong>Personal note:</strong> ${escapeHtml(message.personalMessage.trim())}</p>`
    : "";

  const body = `${escapeHtml(greeting)} You were invited to join <strong>${businessName}</strong> as <strong>${role}</strong>.`;

  const html = renderAtenoEmailShell({
    title: "Team invitation – Ateno",
    headline: `Join ${message.businessName} on Ateno`,
    body,
    bodyHtml: [
      `<p style="margin:0 0 10px;font-size:15px;line-height:1.6;color:#1d1d1f;text-align:center;"><strong>Invited by:</strong> ${inviterName}</p>`,
      `<p style="margin:0 0 10px;font-size:15px;line-height:1.6;color:#1d1d1f;text-align:center;"><strong>Role access:</strong> ${escapeHtml(roleText)}</p>`,
      personalNote,
      `<p style="margin:0 0 14px;font-size:12px;line-height:1.6;color:#86868b;text-align:center;">Expires ${escapeHtml(expires)}. This invite is intended only for ${escapeHtml(message.to)}.</p>`,
    ].join(""),
    ctaUrl: message.acceptanceUrl,
    ctaLabel: "Accept invitation",
    footerNote:
      "This invitation link is single-use and should not be forwarded.",
    siteUrl,
    badge: "Team Invitation",
  });

  const text = [
    greeting,
    "",
    `You were invited to join ${message.businessName} as ${message.role}.`,
    `Invited by: ${message.inviterName}`,
    `Role access: ${roleText}`,
    message.personalMessage?.trim()
      ? `Personal note: ${message.personalMessage.trim()}`
      : "",
    `Expires: ${expires}`,
    "",
    `Accept invitation: ${message.acceptanceUrl}`,
    "",
    "This invitation link is single-use and should not be forwarded.",
  ]
    .filter(Boolean)
    .join("\n");

  return { subject, html, text };
}
