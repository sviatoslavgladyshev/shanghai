import { describe, expect, it } from "vitest";

process.env.NODE_ENV ??= "test";
process.env.EMAIL_DELIVERY_MODE ??= "log";
process.env.DB_HOST ??= "localhost";
process.env.DB_USER ??= "ateno";
process.env.DB_PASSWORD ??= "ateno";
process.env.BUSINESS_PORTAL_URL ??= "https://business.example";
process.env.PLATFORM_ADMIN_PORTAL_URL ??= "https://admin.example";

const { renderBusinessInvitationTemplate } = await import(
  "./business-team-invitation.js"
);
const { renderAtenoEmailShell, greetingForName } = await import(
  "./ateno-email-shell.js"
);

describe("Ateno invitation email templates", () => {
  it("greets by first name", () => {
    expect(greetingForName("Иван")).toBe("Hi Иван,");
    expect(greetingForName("")).toBe("Hi there,");
  });

  it("matches Interra shell structure for team invites", () => {
    const rendered = renderBusinessInvitationTemplate({
      to: "person@example.com",
      firstName: "Alex",
      inviterName: "Taylor",
      businessName: "Кириллица",
      role: "admin",
      expiresAt: new Date("2026-08-06T05:31:15.000Z"),
      personalMessage: "Please join",
      acceptanceUrl: "https://business.example/invite/business?token=abc",
    });

    expect(rendered.subject).toContain("Кириллица");
    expect(rendered.html).toContain("Team Invitation");
    expect(rendered.html).toContain("Hi Alex,");
    expect(rendered.html).toContain("Accept invitation");
    expect(rendered.html).toContain("#0071e3");
    expect(rendered.html).toContain("company-logo-with-text.png");
    expect(rendered.html).toContain("Please join");
    expect(rendered.text).toContain("Hi Alex,");
  });

  it("renders the shared shell with badge and CTA", () => {
    const html = renderAtenoEmailShell({
      title: "Test",
      headline: "Headline",
      body: "Hello body",
      ctaUrl: "https://example.com/cta",
      ctaLabel: "Continue",
      siteUrl: "https://ateno.co",
      badge: "Invite",
    });
    expect(html).toContain("Invite");
    expect(html).toContain("Continue");
    expect(html).toContain("Ateno Inc.");
  });
});
