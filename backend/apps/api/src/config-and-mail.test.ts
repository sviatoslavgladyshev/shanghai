import { afterAll, beforeEach, describe, expect, it, vi } from "vitest";

const originalEnv = { ...process.env };

function applyEnv(overrides: Record<string, string | undefined>) {
  process.env = { ...originalEnv };
  for (const [key, value] of Object.entries(overrides)) {
    if (value === undefined) {
      delete process.env[key];
    } else {
      process.env[key] = value;
    }
  }
}

function baseDatabaseEnv() {
  return {
    DB_HOST: "localhost",
    DB_PORT: "5432",
    DB_NAME: "ateno_china",
    DB_USER: "ateno",
    DB_PASSWORD: "password",
    DB_SSL: "false"
  };
}

beforeEach(() => {
  vi.resetModules();
  vi.restoreAllMocks();
  applyEnv({});
});

afterAll(() => {
  process.env = originalEnv;
});

describe("config scoping", () => {
  it("loads migration/database config in production without mail variables", async () => {
    applyEnv({
      NODE_ENV: "production",
      LOG_LEVEL: "info",
      ...baseDatabaseEnv(),
      PLATFORM_ADMIN_INVITE_FROM_EMAIL: undefined,
      BUSINESS_INVITE_FROM_EMAIL: undefined,
      INVITATION_FROM_EMAIL: undefined,
      EMAIL_DELIVERY_MODE: undefined
    });

    const { databaseConfig } = await import("./config/database.js");
    const { migrationConfig } = await import("./config/migration.js");

    expect(databaseConfig.NODE_ENV).toBe("production");
    expect(migrationConfig.LOG_LEVEL).toBe("info");
  });

  it("allows API startup in development with email delivery disabled", async () => {
    applyEnv({
      NODE_ENV: "development",
      EMAIL_DELIVERY_MODE: "disabled",
      ...baseDatabaseEnv(),
      COGNITO_USER_POOL_ID: undefined,
      COGNITO_CLIENT_IDS: undefined
    });

    const { config } = await import("./config.js");
    expect(config.EMAIL_DELIVERY_MODE).toBe("disabled");
  });

  it("requires invitation senders in production when ses delivery mode is enabled", async () => {
    applyEnv({
      NODE_ENV: "production",
      EMAIL_DELIVERY_MODE: "ses",
      SES_REGION: "ap-southeast-2",
      COGNITO_USER_POOL_ID: "ap-east-1_example",
      COGNITO_CLIENT_IDS: "client-a",
      ...baseDatabaseEnv(),
      INVITATION_FROM_EMAIL: undefined,
      PLATFORM_ADMIN_INVITE_FROM_EMAIL: undefined,
      BUSINESS_INVITE_FROM_EMAIL: undefined
    });

    await expect(import("./config.js")).rejects.toThrow(/sender/i);
  });

  it("requires SES_REGION when ses delivery mode is enabled", async () => {
    applyEnv({
      NODE_ENV: "development",
      EMAIL_DELIVERY_MODE: "ses",
      SES_REGION: undefined,
      ...baseDatabaseEnv()
    });

    await expect(import("./config.js")).rejects.toThrow(/SES_REGION/i);
  });

  it("applies sender precedence with common fallback and per-workflow overrides", async () => {
    applyEnv({
      NODE_ENV: "development",
      EMAIL_DELIVERY_MODE: "log",
      INVITATION_FROM_EMAIL: "common@ateno.example",
      PLATFORM_ADMIN_INVITE_FROM_EMAIL: "admins@ateno.example",
      BUSINESS_INVITE_FROM_EMAIL: "biz@ateno.example",
      ...baseDatabaseEnv()
    });

    const {
      resolveBusinessInvitationSender,
      resolvePlatformAdminInvitationSender
    } = await import("./config.js");

    expect(resolvePlatformAdminInvitationSender()).toBe("admins@ateno.example");
    expect(resolveBusinessInvitationSender()).toBe("biz@ateno.example");
  });

  it("uses the shared invitation fallback sender when workflow-specific values are absent", async () => {
    applyEnv({
      NODE_ENV: "development",
      EMAIL_DELIVERY_MODE: "ses",
      SES_REGION: "ap-southeast-2",
      INVITATION_FROM_EMAIL: "glsvyatoslav@gmail.com",
      PLATFORM_ADMIN_INVITE_FROM_EMAIL: undefined,
      BUSINESS_INVITE_FROM_EMAIL: undefined,
      ...baseDatabaseEnv()
    });

    const {
      resolveBusinessInvitationSender,
      resolvePlatformAdminInvitationSender
    } = await import("./config.js");

    expect(resolvePlatformAdminInvitationSender()).toBe("glsvyatoslav@gmail.com");
    expect(resolveBusinessInvitationSender()).toBe("glsvyatoslav@gmail.com");
  });

  it("does not initialize mail clients when only importing migration dependencies", async () => {
    const sesCtor = vi.fn();
    vi.doMock("@aws-sdk/client-sesv2", () => ({
      SESv2Client: sesCtor,
      SendEmailCommand: class {}
    }));

    applyEnv({
      NODE_ENV: "production",
      ...baseDatabaseEnv(),
      PLATFORM_ADMIN_INVITE_FROM_EMAIL: undefined,
      BUSINESS_INVITE_FROM_EMAIL: undefined,
      INVITATION_FROM_EMAIL: undefined
    });

    await import("./database/pool.js");
    expect(sesCtor).not.toHaveBeenCalled();
  });
});

describe("shared invitation delivery", () => {
  it("supports log mode without a configured sender and without SES initialization", async () => {
    const sesCtor = vi.fn();
    vi.doMock("@aws-sdk/client-sesv2", () => ({
      SESv2Client: sesCtor,
      SendEmailCommand: class {}
    }));

    applyEnv({
      NODE_ENV: "development",
      EMAIL_DELIVERY_MODE: "log",
      ...baseDatabaseEnv(),
      INVITATION_FROM_EMAIL: undefined,
      PLATFORM_ADMIN_INVITE_FROM_EMAIL: undefined
    });

    const { emailService } = await import("./mail/email-service.js");
    const result = await emailService.send({
      fromEmail: null,
      toEmail: "person@example.com",
      subject: "Invitation",
      html: "<p>Invitation</p>",
      text: "Invitation",
      workflow: "platform_admin_invitation"
    });

    expect(result.status).toBe("logged");
    expect(result.providerMessageId).toBeNull();
    expect(sesCtor).not.toHaveBeenCalled();
  });

  it("supports disabled mode without a configured sender and without SES initialization", async () => {
    const sesCtor = vi.fn();
    vi.doMock("@aws-sdk/client-sesv2", () => ({
      SESv2Client: sesCtor,
      SendEmailCommand: class {}
    }));

    applyEnv({
      NODE_ENV: "development",
      EMAIL_DELIVERY_MODE: "disabled",
      ...baseDatabaseEnv(),
      INVITATION_FROM_EMAIL: undefined,
      PLATFORM_ADMIN_INVITE_FROM_EMAIL: undefined,
      BUSINESS_INVITE_FROM_EMAIL: undefined
    });

    const { emailService } = await import("./mail/email-service.js");
    const result = await emailService.send({
      fromEmail: null,
      toEmail: "person@example.com",
      subject: "Invitation",
      html: "<p>Invitation</p>",
      text: "Invitation",
      workflow: "business_invitation"
    });

    expect(result.status).toBe("disabled");
    expect(result.providerMessageId).toBeNull();
    expect(sesCtor).not.toHaveBeenCalled();
  });

  it("returns INVITATION_EMAIL_NOT_CONFIGURED in ses mode when sender cannot be resolved", async () => {
    const sesCtor = vi.fn();
    vi.doMock("@aws-sdk/client-sesv2", () => ({
      SESv2Client: sesCtor,
      SendEmailCommand: class {}
    }));

    applyEnv({
      NODE_ENV: "development",
      EMAIL_DELIVERY_MODE: "ses",
      SES_REGION: "ap-southeast-2",
      ...baseDatabaseEnv(),
      INVITATION_FROM_EMAIL: undefined,
      PLATFORM_ADMIN_INVITE_FROM_EMAIL: undefined
    });

    const { platformAdminInvitationMailer } = await import("./modules/platform-admin/invitation-mailer.js");
    await expect(platformAdminInvitationMailer.send({
      to: "person@example.com",
      role: "support",
      expiresAt: new Date("2026-08-01T00:00:00.000Z"),
      acceptanceUrl: "https://portal.example/invite/platform-admin?token=secret-token"
    })).rejects.toMatchObject({ code: "INVITATION_EMAIL_NOT_CONFIGURED" });
    expect(sesCtor).not.toHaveBeenCalled();
  });

  it("records SES provider message id on successful send", async () => {
    const send = vi.fn(async (_command: unknown) => ({ MessageId: "ses-message-123" }));
    const sesCtor = vi.fn(() => ({ send }));
    vi.doMock("@aws-sdk/client-sesv2", () => ({
      SESv2Client: sesCtor,
      SendEmailCommand: class {
        constructor(public readonly input: unknown) {}
      }
    }));

    applyEnv({
      NODE_ENV: "development",
      EMAIL_DELIVERY_MODE: "ses",
      AWS_REGION: "ap-east-1",
      SES_REGION: "ap-southeast-2",
      ...baseDatabaseEnv(),
      INVITATION_FROM_EMAIL: "glsvyatoslav@gmail.com"
    });

    const { platformAdminInvitationMailer } = await import("./modules/platform-admin/invitation-mailer.js");
    const result = await platformAdminInvitationMailer.send({
      to: "person@example.com",
      inviterEmail: "super-admin@example.com",
      role: "reviewer",
      expiresAt: new Date("2026-08-01T00:00:00.000Z"),
      acceptanceUrl: "https://portal.example/invite/platform-admin?token=secret-token"
    });

    expect(result.status).toBe("sent");
    expect(result.providerMessageId).toBe("ses-message-123");
    expect(sesCtor).toHaveBeenCalledTimes(1);
    expect(sesCtor).toHaveBeenCalledWith({ region: "ap-southeast-2" });
    expect(send).toHaveBeenCalledTimes(1);
    const command = send.mock.calls[0]?.[0] as { input: Record<string, unknown> };
    expect(command.input.FromEmailAddress).toBe("glsvyatoslav@gmail.com");
    expect(command.input).not.toHaveProperty("FromEmailAddressIdentityArn");
    expect(command.input).not.toHaveProperty("SourceArn");
    expect(command.input).not.toHaveProperty("ReturnPathArn");
    expect(command.input).not.toHaveProperty("FeedbackForwardingEmailAddress");
    expect(command.input).not.toHaveProperty("FeedbackForwardingEmailAddressIdentityArn");
    expect(command.input).not.toHaveProperty("ConfigurationSetName");
  });

  it("trims the SES sender and keeps SendEmailCommand free of identity ARN fields", async () => {
    const send = vi.fn(async (_command: unknown) => ({ MessageId: "ses-message-456" }));
    vi.doMock("@aws-sdk/client-sesv2", () => ({
      SESv2Client: vi.fn(() => ({ send })),
      SendEmailCommand: class {
        constructor(public readonly input: unknown) {}
      }
    }));

    applyEnv({
      NODE_ENV: "development",
      EMAIL_DELIVERY_MODE: "ses",
      SES_REGION: "ap-southeast-2",
      ...baseDatabaseEnv(),
      INVITATION_FROM_EMAIL: "  glsvyatoslav@gmail.com  "
    });

    const { teamInvitationMailer } = await import("./modules/business-management/invitation-mailer.js");
    await teamInvitationMailer.send({
      to: "person@example.com",
      inviterName: "Inviter",
      businessName: "Ateno Cafe",
      role: "manager",
      expiresAt: new Date("2026-08-01T00:00:00.000Z"),
      acceptanceUrl: "https://portal.example/invite/business?token=secret-token-business"
    });

    const command = send.mock.calls[0]?.[0] as { input: Record<string, unknown> };
    expect(command.input.FromEmailAddress).toBe("glsvyatoslav@gmail.com");
    expect(command.input).not.toHaveProperty("FromEmailAddressIdentityArn");
    expect(command.input).not.toHaveProperty("SourceArn");
    expect(command.input).not.toHaveProperty("ReturnPathArn");
  });

  it("maps SES sandbox recipient rejection to a clear structured error", async () => {
    const send = vi.fn(async () => {
      const error = new Error("Email address is not verified. The following identities failed the check in region AP-SOUTHEAST-2: unverified@example.com");
      (error as Error & { name: string }).name = "MessageRejected";
      throw error;
    });
    vi.doMock("@aws-sdk/client-sesv2", () => ({
      SESv2Client: vi.fn(() => ({ send })),
      SendEmailCommand: class {}
    }));

    applyEnv({
      NODE_ENV: "development",
      EMAIL_DELIVERY_MODE: "ses",
      SES_REGION: "ap-southeast-2",
      ...baseDatabaseEnv(),
      INVITATION_FROM_EMAIL: "glsvyatoslav@gmail.com"
    });

    const { platformAdminInvitationMailer } = await import("./modules/platform-admin/invitation-mailer.js");
    await expect(platformAdminInvitationMailer.send({
      to: "person@example.com",
      role: "support",
      expiresAt: new Date("2026-08-01T00:00:00.000Z"),
      acceptanceUrl: "https://portal.example/invite/platform-admin?token=secret-token"
    })).rejects.toMatchObject({
      code: "SES_SANDBOX_RECIPIENT_NOT_VERIFIED",
      category: "recipient_verification",
      retryable: false
    });
  });

  it("logs sanitized SES AccessDenied metadata without invitation tokens", async () => {
    const send = vi.fn(async () => {
      const error = new Error("User is not authorized to perform ses:SendEmail on resource arn:aws:ses:ap-southeast-2:729545760730:identity/example.com");
      (error as Error & {
        name: string;
        $metadata: { requestId: string; httpStatusCode: number };
      }).name = "AccessDeniedException";
      (error as Error & {
        $metadata: { requestId: string; httpStatusCode: number };
      }).$metadata = { requestId: "aws-request-123", httpStatusCode: 403 };
      throw error;
    });
    vi.doMock("@aws-sdk/client-sesv2", () => ({
      SESv2Client: vi.fn(() => ({ send })),
      SendEmailCommand: class {
        constructor(public readonly input: unknown) {}
      }
    }));

    applyEnv({
      NODE_ENV: "development",
      EMAIL_DELIVERY_MODE: "ses",
      SES_REGION: "ap-southeast-2",
      ...baseDatabaseEnv(),
      INVITATION_FROM_EMAIL: "glsvyatoslav@gmail.com"
    });

    const errorLog = vi.spyOn(console, "error").mockImplementation(() => undefined);
    const { platformAdminInvitationMailer } = await import("./modules/platform-admin/invitation-mailer.js");
    await expect(platformAdminInvitationMailer.send({
      to: "person@example.com",
      role: "support",
      expiresAt: new Date("2026-08-01T00:00:00.000Z"),
      acceptanceUrl: "https://portal.example/invite/platform-admin?token=secret-token"
    })).rejects.toMatchObject({
      code: "SES_ACCESS_DENIED",
      category: "permanent",
      retryable: false
    });

    const log = String(errorLog.mock.calls[0]?.[0] ?? "");
    expect(log).toContain("\"workflow\":\"platform_admin_invitation\"");
    expect(log).toContain("\"sesRegion\":\"ap-southeast-2\"");
    expect(log).toContain("\"from\":\"glsvyatoslav@gmail.com\"");
    expect(log).toContain("\"recipientDomain\":\"example.com\"");
    expect(log).toContain("\"awsErrorName\":\"AccessDeniedException\"");
    expect(log).toContain("\"awsRequestId\":\"aws-request-123\"");
    expect(log).toContain("\"httpStatusCode\":403");
    expect(log).not.toContain("secret-token");
    expect(log).not.toContain("/invite/platform-admin");
    expect(log).not.toContain("Html");
    expect(log).not.toContain("Text");
  });

  it("uses shared delivery and never logs raw invitation tokens", async () => {
    applyEnv({
      NODE_ENV: "development",
      EMAIL_DELIVERY_MODE: "log",
      INVITATION_FROM_EMAIL: "invitations@ateno.example",
      ...baseDatabaseEnv()
    });

    const info = vi.spyOn(console, "info").mockImplementation(() => undefined);
    const { platformAdminInvitationMailer } = await import("./modules/platform-admin/invitation-mailer.js");
    const { teamInvitationMailer } = await import("./modules/business-management/invitation-mailer.js");

    await platformAdminInvitationMailer.send({
      to: "person@example.com",
      inviterEmail: "super-admin@example.com",
      role: "reviewer",
      expiresAt: new Date("2026-08-01T00:00:00.000Z"),
      acceptanceUrl: "https://portal.example/invite/platform-admin?token=secret-token"
    });

    await teamInvitationMailer.send({
      to: "person@example.com",
      inviterName: "Inviter",
      businessName: "Ateno Cafe",
      role: "manager",
      expiresAt: new Date("2026-08-01T00:00:00.000Z"),
      acceptanceUrl: "https://portal.example/invite/business?token=secret-token-business"
    });

    const combinedLogs = info.mock.calls.flatMap((args) => args).join("\n");
    expect(combinedLogs).not.toContain("secret-token");
    expect(combinedLogs).not.toContain("secret-token-business");
    expect(combinedLogs).not.toContain("/invite/platform-admin");
    expect(combinedLogs).not.toContain("/invite/business");
  });
});
