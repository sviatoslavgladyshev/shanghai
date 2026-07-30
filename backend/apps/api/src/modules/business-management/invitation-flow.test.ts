import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

const routesFile = path.join(process.cwd(), "src", "modules", "business-management", "routes.ts");
const migrationFile = path.join(process.cwd(), "src", "database", "migrations", "003_business_access_admin.sql");
const routesSource = readFileSync(routesFile, "utf8");
const migrationSource = readFileSync(migrationFile, "utf8");

describe("business invitation migration", () => {
  it("creates invitation table and single pending-email constraint per business", () => {
    expect(migrationSource).toContain("CREATE TABLE business_invitations");
    expect(migrationSource).toContain("business_invitations_pending_email_idx");
    expect(migrationSource).toContain("WHERE status='pending'");
  });
});

describe("business invitation routes", () => {
  it("exposes invitation create/resend/revoke endpoints", () => {
    expect(routesSource).toContain('app.post("/businesses/:businessId/invitations"');
    expect(routesSource).toContain('app.post("/businesses/:businessId/invitations/:invitationId/resend"');
    expect(routesSource).toContain('app.post("/businesses/:businessId/invitations/:invitationId/revoke"');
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
