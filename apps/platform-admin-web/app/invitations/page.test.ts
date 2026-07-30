import { existsSync, readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

const invitationsPage = path.join(process.cwd(), "app", "invitations", "page.tsx");
const acceptPage = path.join(process.cwd(), "app", "invite", "platform-admin", "page.tsx");
const layoutFile = path.join(process.cwd(), "app", "layout.tsx");
const source = readFileSync(invitationsPage, "utf8");
const acceptSource = readFileSync(acceptPage, "utf8");
const layoutSource = readFileSync(layoutFile, "utf8");

describe("platform-admin invitation UI", () => {
  it("shows a useful empty state and role descriptions", () => {
    expect(source).toContain("No platform administrator invitations yet.");
    expect(source).toContain("Reviewer:");
    expect(source).toContain("Support:");
    expect(source).toContain("Super admin:");
  });

  it("calls dedicated platform-admin invitation and admin-management endpoints", () => {
    expect(source).toContain('"/platform-admin/invitations"');
    expect(source).toContain('"/platform-admin/administrators"');
    expect(source).toContain("`/platform-admin/administrators/${sub}/role`");
    expect(source).toContain("`/platform-admin/administrators/${sub}`");
  });

  it("keeps management controls gated by server-returned super_admin role", () => {
    expect(source).toContain('auth.admin?.role === "super_admin"');
    expect(source).toContain("Read-only mode. Only super admins can invite");
  });

  it("shows clear SES sandbox guidance and invitation delivery metadata", () => {
    expect(source).toContain("SES_SANDBOX_RECIPIENT_NOT_VERIFIED");
    expect(source).toContain("cannot receive invitations");
    expect(source).not.toContain("Amazon SES");
    expect(source).toContain("Delivery");
    expect(source).toContain("deliveryStatus");
    expect(source).toContain("providerMessageId");
  });

  it("supports invitation acceptance flow with sign-in redirect and server confirmation", () => {
    expect(acceptSource).toContain('"/platform-admin/invitations/accept"');
    expect(acceptSource).toContain('"/platform-admin/me"');
    expect(acceptSource).toContain('status === 401');
    expect(acceptSource).toContain('window.location.assign(`/sign-in?next=${encodeURIComponent(next)}`)');
  });
});

describe("favicon metadata", () => {
  it("adds an app-router favicon source and metadata reference", () => {
    expect(existsSync(path.join(process.cwd(), "app", "favicon.ico"))).toBe(true);
    expect(layoutSource).toContain("/favicon.ico");
  });
});
