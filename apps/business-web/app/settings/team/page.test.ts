import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

const teamPage = path.join(process.cwd(), "app", "settings", "team", "page.tsx");
const source = readFileSync(teamPage, "utf8");

describe("business invitation team settings UI", () => {
  it("maps SES sandbox recipient failures to a clear user-facing message", () => {
    expect(source).toContain("SES_SANDBOX_RECIPIENT_NOT_VERIFIED");
    expect(source).toContain("recipient must be verified in SES");
  });

  it("shows invitation delivery metadata while keeping resend action available", () => {
    expect(source).toContain("deliveryStatus");
    expect(source).toContain("deliveryErrorCode");
    expect(source).toContain("providerMessageId");
    expect(source).toContain("action:\"resend\"");
  });
});
