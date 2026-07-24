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
  return messages[name] ?? "Не удалось выполнить операцию. Попробуйте ещё раз.";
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
