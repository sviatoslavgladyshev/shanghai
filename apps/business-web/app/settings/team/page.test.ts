import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

const teamPage = path.join(process.cwd(), "app", "settings", "team", "page.tsx");
const staffPanel = path.join(
  process.cwd(),
  "components",
  "staff",
  "staff-panel.tsx",
);
const teamSource = readFileSync(teamPage, "utf8");
const staffSource = readFileSync(staffPanel, "utf8");

describe("business invitation team settings UI", () => {
  it("keeps /settings/team as a StaffPanel deep link", () => {
    expect(teamSource).toContain("StaffPanel");
    expect(teamSource).toContain("DashboardShell");
  });

  it("maps SES delivery failures to a clear user-facing message", () => {
    expect(staffSource).toContain("SES_SANDBOX_RECIPIENT_NOT_VERIFIED");
    expect(staffSource).toMatch(/Не удалось отправить письмо|Проверьте email/i);
    expect(staffSource).not.toMatch(/Amazon SES|песочниц/i);
  });

  it("keeps resend and revoke invitation actions", () => {
    expect(staffSource).toContain('"resend"');
    expect(staffSource).toContain('"revoke"');
  });
});
