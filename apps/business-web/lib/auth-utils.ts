export const normalizeEmail = (email: string) => email.trim().toLowerCase();

export function validEmail(email: string) {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalizeEmail(email));
}

export function passwordError(password: string): string | undefined {
  if (password.length < 10) return "Пароль должен содержать минимум 10 символов.";
  if (!/[a-z]/.test(password)) return "Добавьте строчную латинскую букву.";
  if (!/[A-Z]/.test(password)) return "Добавьте заглавную латинскую букву.";
  if (!/\d/.test(password)) return "Добавьте хотя бы одну цифру.";
}

const safeAccountMessage =
  "Не удалось продолжить. Проверьте введённые данные или восстановите пароль.";

export function authErrorMessage(error: unknown): string {
  const name = error && typeof error === "object" && "name" in error
    ? String(error.name) : "";
  const code = error && typeof error === "object" && "code" in error
    ? String((error as { code?: unknown }).code ?? "")
    : "";
  const rawMessage = error instanceof Error ? error.message.trim() : "";

  if (code === "EMAIL_IN_USE" || rawMessage.includes("already exists")) {
    return "Аккаунт с этим email уже существует. Войдите по email и паролю или другим способом.";
  }
  if (code === "EMAIL_REQUIRED") {
    return "Apple не передал email. Сбросьте доступ приложения в настройках Apple ID и попробуйте снова.";
  }
  if (code === "INVALID_ID_TOKEN") {
    return "Не удалось проверить вход. Попробуйте ещё раз.";
  }
  if (code === "INVALID_CLIENT_ID") {
    return "Конфигурация входа устарела. Обновите страницу и попробуйте снова.";
  }

  const messages: Record<string, string> = {
    UsernameExistsException: "Аккаунт уже зарегистрирован. Попробуйте войти или восстановить пароль.",
    UserNotFoundException: safeAccountMessage,
    NotAuthorizedException: safeAccountMessage,
    UserNotConfirmedException: "Сначала подтвердите адрес электронной почты.",
    CodeMismatchException: "Неверный код подтверждения.",
    ExpiredCodeException: "Срок действия кода истёк. Запросите новый код.",
    LimitExceededException: "Слишком много попыток. Попробуйте позже.",
    TooManyRequestsException: "Слишком много запросов. Подождите и попробуйте снова.",
    PasswordResetRequiredException: "Необходимо установить новый пароль.",
    InvalidPasswordException: "Пароль не соответствует требованиям безопасности.",
  };
  if (messages[name]) return messages[name];
  if (rawMessage && !rawMessage.startsWith("Social sign-in failed")) return rawMessage;
  return "Не удалось выполнить операцию. Попробуйте ещё раз.";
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
