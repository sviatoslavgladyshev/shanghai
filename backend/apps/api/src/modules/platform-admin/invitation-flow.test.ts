import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

const routesFile = path.join(process.cwd(), "src", "modules", "platform-admin", "routes.ts");
const migrationFile = path.join(process.cwd(), "src", "database", "migrations", "005_platform_admin_invitations.sql");
const routesSource = readFileSync(routesFile, "utf8");
const migrationSource = readFileSync(migrationFile, "utf8");

describe("platform admin invitation migration", () => {
  it("creates a dedicated invitation table and pending-email uniqueness", () => {
    expect(migrationSource).toContain("CREATE TABLE platform_admin_invitations");
    expect(migrationSource).toContain("platform_admin_invitations_pending_email_idx");
    expect(migrationSource).toContain("WHERE status='pending'");
  });

  it("protects the last active super admin at the database level", () => {
    expect(migrationSource).toContain("prevent_last_platform_super_admin");
    expect(migrationSource).toContain("platform_admin_last_super_admin_required");
    expect(migrationSource).toContain("CREATE TRIGGER platform_admins_last_super_admin");
  });
});

describe("platform admin invitation routes", () => {
  it("exposes dedicated platform-admin invitation endpoints", () => {
    expect(routesSource).toContain('app.get("/platform-admin/invitations"');
    expect(routesSource).toContain('app.post("/platform-admin/invitations"');
    expect(routesSource).toContain('app.post("/platform-admin/invitations/accept"');
    expect(routesSource).toContain('app.post("/platform-admin/invitations/:invitationId/resend"');
    expect(routesSource).toContain('app.post("/platform-admin/invitations/:invitationId/revoke"');
  });

  it("enforces super-admin-only invitation and administrator mutations", () => {
    expect(routesSource).toContain("const admin = await requireSuperAdmin(request);");
    expect(routesSource).toContain('app.patch("/platform-admin/administrators/:userSub/role"');
    expect(routesSource).toContain('app.delete("/platform-admin/administrators/:userSub"');
  });

  it("hashes invitation tokens and validates invited email on acceptance", () => {
    expect(routesSource).toContain("createHash(\"sha512\")");
    expect(routesSource).toContain("INVITATION_EMAIL_MISMATCH");
    expect(routesSource).toContain("INVITATION_UNAVAILABLE");
    expect(routesSource).toContain("token_hash=encode(gen_random_bytes(32),'hex')");
  });

  it("records audit events for invitation and administrator changes", () => {
    expect(routesSource).toContain("platform_admin.invitation_created");
    expect(routesSource).toContain("platform_admin.invitation_resent");
    expect(routesSource).toContain("platform_admin.invitation_revoked");
    expect(routesSource).toContain("platform_admin.invitation_accepted");
    expect(routesSource).toContain("platform_admin.role_changed");
    expect(routesSource).toContain("platform_admin.deactivated");
  });

  it("persists non-SES delivery statuses and returns delivery metadata", () => {
    expect(routesSource).toContain("SET delivery_status=$2");
    expect(routesSource).toContain("provider_message_id=$3");
    expect(routesSource).toContain("SET delivery_status='failed'");
    expect(routesSource).toContain("delivery_error_code=$2");
    expect(routesSource).toContain("delivery_error_category=$3");
    expect(routesSource).toContain("send_attempt_count=send_attempt_count+1");
    expect(routesSource).toContain("deliveryStatus");
    expect(routesSource).toContain("providerMessageId");
    expect(routesSource).not.toContain("developmentAcceptanceToken");
  });

  it("maps SES delivery errors to clear API codes", () => {
    expect(routesSource).toContain("SES_SANDBOX_RECIPIENT_NOT_VERIFIED");
    expect(routesSource).toContain("cannot receive invitations");
    expect(routesSource).not.toContain("Amazon SES");
    expect(routesSource).toContain("SES_ACCESS_DENIED");
    expect(routesSource).toContain("SES_MESSAGE_REJECTED");
    expect(routesSource).toContain("SES_DELIVERY_FAILED");
  });
});
