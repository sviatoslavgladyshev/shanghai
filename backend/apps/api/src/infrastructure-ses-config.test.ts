import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

const stackFile = path.join(
  process.cwd(),
  "..",
  "..",
  "infrastructure",
  "cdk",
  "lib",
  "platform-stack.ts"
);
const devConfigFile = path.join(
  process.cwd(),
  "..",
  "..",
  "infrastructure",
  "cdk",
  "config",
  "dev.json"
);

const stackSource = readFileSync(stackFile, "utf8");
const devConfigSource = readFileSync(devConfigFile, "utf8");

describe("infrastructure SES wiring", () => {
  it("configures API SES region independently from AWS region", () => {
    expect(stackSource).toContain("const sesRegion = c.sesRegion ?? \"ap-southeast-2\"");
    expect(stackSource).toContain("apiEnvironment.SES_REGION = sesRegion");
  });

  it("keeps invitation/email config out of the migration container environment", () => {
    expect(stackSource).toContain("const migrationEnvironment: Record<string, string>");
    expect(stackSource).not.toContain("migrationEnvironment.EMAIL_DELIVERY_MODE");
    expect(stackSource).not.toContain("migrationEnvironment.SES_REGION");
    expect(stackSource).not.toContain("migrationEnvironment.INVITATION_FROM_EMAIL");
  });

  it("limits API task SES permission to the Sydney sender identity ARN", () => {
    expect(stackSource).toContain("actions: [\"ses:SendEmail\"]");
    expect(stackSource).toContain(
      "`arn:${this.partition}:ses:${sesRegion}:${this.account}:identity/${invitationFromEmail}`"
    );
  });

  it("sets dev deployment defaults for SES mode and sender", () => {
    expect(devConfigSource).toContain('"emailDeliveryMode": "ses"');
    expect(devConfigSource).toContain('"sesRegion": "ap-southeast-2"');
    expect(devConfigSource).toContain('"invitationFromEmail": "glsvyatoslav@gmail.com"');
  });
});
