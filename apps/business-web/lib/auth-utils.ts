export const normalizeEmail = (email: string) => email.trim().toLowerCase();

export function validEmail(email: string) {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalizeEmail(email));
}

export function passwordError(password: string): string | undefined {
  const key = passwordValidationKey(password);
  if (!key) return undefined;
  const fallbacks: Record<string, string> = {
    "auth.passwordField.minLength": "Пароль должен содержать минимум 10 символов.",
    "auth.passwordField.needLowercase": "Добавьте строчную латинскую букву.",
    "auth.passwordField.needUppercase": "Добавьте заглавную латинскую букву.",
    "auth.passwordField.needDigit": "Добавьте хотя бы одну цифру.",
  };
  return fallbacks[key];
}

export function passwordValidationKey(password: string): string | undefined {
  if (password.length < 10) return "auth.passwordField.minLength";
  if (!/[a-z]/.test(password)) return "auth.passwordField.needLowercase";
  if (!/[A-Z]/.test(password)) return "auth.passwordField.needUppercase";
  if (!/\d/.test(password)) return "auth.passwordField.needDigit";
}

export type TranslateFn = (
  key: string,
  vars?: Record<string, string | number>,
) => string;

const safeAccountMessage =
  "Не удалось продолжить. Проверьте введённые данные или восстановите пароль.";

/** Strip infra jargon (Cognito / AWS / SES) from messages shown to end users. */
export function authFacingMessage(raw: string): string {
  const message = raw.trim();
  if (!message) return "Не удалось выполнить операцию. Попробуйте ещё раз.";
  const lower = message.toLowerCase();
  if (
    lower.includes("sandbox") &&
    (lower.includes("ses") || lower.includes("recipient") || lower.includes("verified"))
  ) {
    return "Сейчас нельзя отправить письмо на этот адрес. Попросите получателя подтвердить email или обратитесь в поддержку.";
  }
  if (/\b(cognito|amazon\s+ses|aws|hosted ui)\b/i.test(message)) {
    return "Не удалось выполнить операцию. Попробуйте ещё раз.";
  }
  return message;
}

/** True for connectivity failures — never treat as a dead session. */
export function isNetworkError(error: unknown): boolean {
  if (typeof navigator !== "undefined" && navigator.onLine === false) {
    return true;
  }
  if (error instanceof TypeError) {
    const message = error.message.toLowerCase();
    if (
      message.includes("failed to fetch") ||
      message.includes("networkerror") ||
      message.includes("load failed") ||
      message.includes("network request failed")
    ) {
      return true;
    }
  }
  const name =
    error && typeof error === "object" && "name" in error
      ? String((error as { name?: unknown }).name ?? "")
      : "";
  const message = error instanceof Error ? error.message : String(error ?? "");
  const haystack = `${name} ${message}`.toLowerCase();
  return (
    name === "NetworkError" ||
    name === "TimeoutError" ||
    haystack.includes("failed to fetch") ||
    haystack.includes("networkerror") ||
    haystack.includes("network request failed") ||
    haystack.includes("load failed") ||
    haystack.includes("offline") ||
    haystack.includes("err_internet_disconnected") ||
    haystack.includes("err_network")
  );
}

/** Session is dead (deleted user, expired refresh, etc.) — retrying won't help. */
export function isUnrecoverableAuthError(error: unknown): boolean {
  if (isNetworkError(error)) return false;
  const name = error && typeof error === "object" && "name" in error
    ? String((error as { name?: unknown }).name ?? "")
    : "";
  const code = error && typeof error === "object" && "code" in error
    ? String((error as { code?: unknown }).code ?? "")
    : "";
  const message = error instanceof Error ? error.message : String(error ?? "");
  const haystack = `${name} ${code} ${message}`.toLowerCase();
  // Do NOT treat bare HTTP 401 or "token is unavailable" as instantly fatal —
  // offline / refresh races can produce those while the user is still logged in.
  // AUTH_REQUIRED / INVALID_ACCESS_TOKEN from /me after Cognito wipe are fatal.
  return (
    name === "UserNotFoundException" ||
    name === "NotAuthorizedException" ||
    name === "UserUnAuthenticatedException" ||
    code === "AUTH_REQUIRED" ||
    code === "INVALID_ACCESS_TOKEN" ||
    haystack.includes("user does not exist") ||
    haystack.includes("auth_required") ||
    haystack.includes("invalid_access_token") ||
    haystack.includes("no current user") ||
    haystack.includes("notauthorizedexception") ||
    haystack.includes("usernotfoundexception") ||
    haystack.includes("invalid_grant") ||
    haystack.includes("session is no longer valid")
  );
}

/** Cognito rejects confirmSignUp when the user is already CONFIRMED. */
export function isAlreadyConfirmedSignUpError(error: unknown): boolean {
  const name =
    error && typeof error === "object" && "name" in error
      ? String((error as { name?: unknown }).name ?? "")
      : "";
  const message = error instanceof Error ? error.message : String(error ?? "");
  const haystack = `${name} ${message}`.toLowerCase();
  return (
    haystack.includes("current status is confirmed") ||
    haystack.includes("already been confirmed") ||
    haystack.includes("user cannot be confirmed") ||
    haystack.includes("already confirmed")
  );
}

export function authErrorMessage(error: unknown): string {
  return authErrorMessageLocalized(error, (key) => {
    const fallbacks: Record<string, string> = {
      "auth.errors.generic": "Не удалось выполнить операцию. Попробуйте ещё раз.",
      "auth.errors.safeAccount": safeAccountMessage,
      "auth.errors.emailInUse":
        "Аккаунт с этим email уже существует. Войдите по email и паролю или другим способом.",
      "auth.errors.emailRequired":
        "Apple не передал email. Сбросьте доступ приложения в настройках Apple ID и попробуйте снова.",
      "auth.errors.invalidIdToken": "Не удалось проверить вход. Попробуйте ещё раз.",
      "auth.errors.invalidClientId":
        "Конфигурация входа устарела. Обновите страницу и попробуйте снова.",
      "auth.errors.alreadyConfirmed":
        "Email уже подтверждён. Войдите с паролем или восстановите его.",
      "auth.errors.usernameExists":
        "Аккаунт уже зарегистрирован. Попробуйте войти или восстановить пароль.",
      "auth.errors.notConfirmed": "Сначала подтвердите адрес электронной почты.",
      "auth.errors.codeMismatch": "Неверный код подтверждения.",
      "auth.errors.expiredCode": "Срок действия кода истёк. Запросите новый код.",
      "auth.errors.limitExceeded": "Слишком много попыток. Попробуйте позже.",
      "auth.errors.tooManyRequests":
        "Слишком много запросов. Подождите и попробуйте снова.",
      "auth.errors.passwordResetRequired": "Необходимо установить новый пароль.",
      "auth.errors.invalidPassword":
        "Пароль не соответствует требованиям безопасности.",
      "auth.errors.autoSignIn":
        "Email подтверждён. Войдите вручную с паролем, который задали при регистрации.",
      "auth.errors.sesSandbox":
        "Сейчас нельзя отправить письмо на этот адрес. Попросите получателя подтвердить email или обратитесь в поддержку.",
    };
    return fallbacks[key] ?? key;
  });
}

export function authErrorMessageLocalized(
  error: unknown,
  t: TranslateFn,
): string {
  const name = error && typeof error === "object" && "name" in error
    ? String(error.name) : "";
  const code = error && typeof error === "object" && "code" in error
    ? String((error as { code?: unknown }).code ?? "")
    : "";
  const rawMessage = error instanceof Error ? error.message.trim() : "";

  if (code === "EMAIL_IN_USE" || rawMessage.includes("already exists")) {
    return t("auth.errors.emailInUse");
  }
  if (code === "EMAIL_REQUIRED") {
    return t("auth.errors.emailRequired");
  }
  if (code === "INVALID_ID_TOKEN") {
    return t("auth.errors.invalidIdToken");
  }
  if (code === "INVALID_CLIENT_ID") {
    return t("auth.errors.invalidClientId");
  }

  if (isAlreadyConfirmedSignUpError(error)) {
    return t("auth.errors.alreadyConfirmed");
  }

  const messages: Record<string, string> = {
    UsernameExistsException: "auth.errors.usernameExists",
    UserNotFoundException: "auth.errors.safeAccount",
    NotAuthorizedException: "auth.errors.safeAccount",
    UserNotConfirmedException: "auth.errors.notConfirmed",
    CodeMismatchException: "auth.errors.codeMismatch",
    ExpiredCodeException: "auth.errors.expiredCode",
    LimitExceededException: "auth.errors.limitExceeded",
    TooManyRequestsException: "auth.errors.tooManyRequests",
    PasswordResetRequiredException: "auth.errors.passwordResetRequired",
    InvalidPasswordException: "auth.errors.invalidPassword",
    AutoSignInException: "auth.errors.autoSignIn",
  };
  if (messages[name]) return t(messages[name]);
  if (rawMessage && !rawMessage.startsWith("Social sign-in failed")) {
    return authFacingMessageLocalized(rawMessage, t);
  }
  return t("auth.errors.generic");
}

function authFacingMessageLocalized(raw: string, t: TranslateFn): string {
  const message = raw.trim();
  if (!message) return t("auth.errors.generic");
  const lower = message.toLowerCase();
  if (
    lower.includes("sandbox") &&
    (lower.includes("ses") || lower.includes("recipient") || lower.includes("verified"))
  ) {
    return t("auth.errors.sesSandbox");
  }
  if (/\b(cognito|amazon\s+ses|aws|hosted ui)\b/i.test(message)) {
    return t("auth.errors.generic");
  }
  return message;
}

export function safeReturnTo(value: string | null | undefined) {
  return value?.startsWith("/") && !value.startsWith("//") ? value : "/overview";
}

export type ChallengeKind = "sms" | "email" | "totp" | "new-password";

export function challengeForStep(step: string): ChallengeKind | undefined {
  const supported: Record<string, ChallengeKind> = {
    CONFIRM_SIGN_IN_WITH_SMS_CODE: "sms",
    CONFIRM_SIGN_IN_WITH_EMAIL_CODE: "email",
    CONFIRM_SIGN_IN_WITH_TOTP_CODE: "totp",
    CONFIRM_SIGN_IN_WITH_NEW_PASSWORD_REQUIRED: "new-password",
  };
  return supported[step];
}
