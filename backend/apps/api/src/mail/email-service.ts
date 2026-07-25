import { SESv2Client, SendEmailCommand } from "@aws-sdk/client-sesv2";
import {
  config,
  ConfigurationError,
  invitationMailRegion,
  type EmailDeliveryMode
} from "../config.js";

export type EmailDeliveryCategory =
  | "configuration"
  | "recipient_verification"
  | "temporary"
  | "permanent"
  | "disabled";

export class EmailDeliveryError extends Error {
  readonly code: string;
  readonly category: EmailDeliveryCategory;
  readonly retryable: boolean;

  constructor(
    message: string,
    input: { code: string; category: EmailDeliveryCategory; retryable: boolean }
  ) {
    super(message);
    this.name = "EmailDeliveryError";
    this.code = input.code;
    this.category = input.category;
    this.retryable = input.retryable;
  }
}

export type EmailSendInput = {
  fromEmail: string | null;
  toEmail: string;
  subject: string;
  html: string;
  text: string;
  workflow: "platform_admin_invitation" | "business_invitation";
};

export type EmailSendResult = {
  providerMessageId: string | null;
  mode: EmailDeliveryMode;
  status: "sent" | "logged" | "disabled";
};

function classifySesError(error: unknown): { code: string; category: EmailDeliveryCategory; retryable: boolean } {
  const message = error && typeof error === "object" && "message" in error
    ? String((error as { message: unknown }).message)
    : "";
  const code = error && typeof error === "object" && "name" in error
    ? String((error as { name: unknown }).name)
    : "SES_SEND_FAILED";

  if (code === "MessageRejected" && /email address is not verified/i.test(message)) {
    return {
      code: "SES_SANDBOX_RECIPIENT_NOT_VERIFIED",
      category: "recipient_verification",
      retryable: false
    };
  }

  if (code === "AccessDeniedException") {
    return {
      code: "SES_ACCESS_DENIED",
      category: "permanent",
      retryable: false
    };
  }

  if (code === "MessageRejected") {
    return {
      code: "SES_MESSAGE_REJECTED",
      category: "permanent",
      retryable: false
    };
  }

  const temporary = new Set([
    "ThrottlingException",
    "TooManyRequestsException",
    "ServiceUnavailableException",
    "InternalServiceErrorException",
    "RequestTimeout"
  ]);
  return {
    code: code === "SES_SEND_FAILED" ? "SES_DELIVERY_FAILED" : code,
    category: temporary.has(code) ? "temporary" : "permanent",
    retryable: temporary.has(code)
  };
}

function recipientDomain(email: string): string | null {
  const domain = email.trim().split("@")[1];
  return domain ? domain.toLowerCase() : null;
}

function awsErrorMetadata(error: unknown): {
  name: string | null;
  code: string | null;
  message: string | null;
  requestId: string | null;
  httpStatusCode: number | null;
} {
  if (!error || typeof error !== "object") {
    return {
      name: null,
      code: null,
      message: null,
      requestId: null,
      httpStatusCode: null
    };
  }

  const value = error as {
    name?: unknown;
    Code?: unknown;
    code?: unknown;
    message?: unknown;
    $metadata?: {
      requestId?: unknown;
      httpStatusCode?: unknown;
    };
  };
  return {
    name: typeof value.name === "string" ? value.name : null,
    code: typeof value.Code === "string"
      ? value.Code
      : typeof value.code === "string" ? value.code : null,
    message: typeof value.message === "string" ? value.message : null,
    requestId: typeof value.$metadata?.requestId === "string" ? value.$metadata.requestId : null,
    httpStatusCode: typeof value.$metadata?.httpStatusCode === "number"
      ? value.$metadata.httpStatusCode
      : null
  };
}

export function deliveryErrorMetadata(error: unknown): {
  code: string;
  category: EmailDeliveryCategory;
  retryable: boolean;
} {
  if (error instanceof EmailDeliveryError) {
    return { code: error.code, category: error.category, retryable: error.retryable };
  }
  if (error && typeof error === "object" && "code" in error) {
    return {
      code: String((error as { code: unknown }).code),
      category: "permanent",
      retryable: false
    };
  }
  return { code: "DELIVERY_FAILED", category: "permanent", retryable: false };
}

class EmailService {
  private readonly mode: EmailDeliveryMode;
  private ses: SESv2Client | null = null;

  constructor(mode: EmailDeliveryMode) {
    this.mode = mode;
  }

  private sesClient(): SESv2Client {
    try {
      this.ses ??= new SESv2Client({ region: invitationMailRegion() });
    } catch (error) {
      if (error instanceof ConfigurationError) {
        throw new EmailDeliveryError(error.message, {
          code: error.code,
          category: "configuration",
          retryable: false
        });
      }
      throw error;
    }
    return this.ses;
  }

  async send(input: EmailSendInput): Promise<EmailSendResult> {
    if (this.mode === "disabled") {
      console.info(JSON.stringify({
        event: "invitation_email_delivery",
        workflow: input.workflow,
        mode: this.mode,
        to: input.toEmail,
        from: input.fromEmail
      }));
      return { providerMessageId: null, mode: this.mode, status: "disabled" };
    }

    if (this.mode === "log") {
      console.info(JSON.stringify({
        event: "invitation_email_delivery",
        workflow: input.workflow,
        mode: this.mode,
        to: input.toEmail,
        from: input.fromEmail
      }));
      return { providerMessageId: null, mode: this.mode, status: "logged" };
    }

    if (!input.fromEmail) {
      throw new EmailDeliveryError("Invitation email sender is not configured.", {
        code: "INVITATION_EMAIL_NOT_CONFIGURED",
        category: "configuration",
        retryable: false
      });
    }

    try {
      const response = await this.sesClient().send(new SendEmailCommand({
        FromEmailAddress: input.fromEmail,
        Destination: { ToAddresses: [input.toEmail] },
        Content: {
          Simple: {
            Subject: { Data: input.subject, Charset: "UTF-8" },
            Body: {
              Html: { Data: input.html, Charset: "UTF-8" },
              Text: { Data: input.text, Charset: "UTF-8" }
            }
          }
        }
      }));
      console.info(JSON.stringify({
        event: "invitation_email_delivery",
        workflow: input.workflow,
        mode: this.mode,
        to: input.toEmail,
        from: input.fromEmail,
        providerMessageId: response.MessageId ?? null
      }));
      return { providerMessageId: response.MessageId ?? null, mode: this.mode, status: "sent" };
    } catch (error) {
      const classified = classifySesError(error);
      const aws = awsErrorMetadata(error);
      console.error(JSON.stringify({
        event: "invitation_email_delivery_failed",
        workflow: input.workflow,
        mode: this.mode,
        sesRegion: invitationMailRegion(),
        from: input.fromEmail,
        recipientDomain: recipientDomain(input.toEmail),
        errorCode: classified.code,
        errorCategory: classified.category,
        awsErrorName: aws.name,
        awsErrorCode: aws.code,
        awsErrorMessage: aws.message,
        awsRequestId: aws.requestId,
        httpStatusCode: aws.httpStatusCode
      }));
      throw new EmailDeliveryError("Invitation email delivery failed.", classified);
    }
  }
}

export const emailService = new EmailService(config.EMAIL_DELIVERY_MODE);
