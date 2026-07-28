export type CameraFailureKind =
  | "permission-denied"
  | "no-device"
  | "device-busy"
  | "insecure"
  | "unsupported"
  | "unknown";

export function classifyCameraError(error: unknown): {
  kind: CameraFailureKind;
  title: string;
  description: string;
} {
  const message = error instanceof Error ? error.message : String(error ?? "");
  const normalized = message.toLowerCase();

  if (
    normalized.includes("notallowed") ||
    normalized.includes("permission") ||
    normalized.includes("denied") ||
    normalized.includes("not allowed")
  ) {
    return {
      kind: "permission-denied",
      title: "Нет доступа к камере",
      description:
        "Разрешите доступ к камере в настройках браузера или введите код вручную.",
    };
  }

  if (
    normalized.includes("notfound") ||
    normalized.includes("requested device not found") ||
    normalized.includes("no camera") ||
    normalized.includes("no video input")
  ) {
    return {
      kind: "no-device",
      title: "Камера не найдена",
      description: "Подключите камеру или используйте ручной ввод.",
    };
  }

  if (
    normalized.includes("notreadable") ||
    normalized.includes("trackstart") ||
    normalized.includes("could not start") ||
    normalized.includes("in use") ||
    normalized.includes("busy")
  ) {
    return {
      kind: "device-busy",
      title: "Камера занята",
      description:
        "Закройте другое приложение, использующее камеру, и повторите попытку.",
    };
  }

  if (
    normalized.includes("secure") ||
    normalized.includes("https") ||
    normalized.includes("insecure")
  ) {
    return {
      kind: "insecure",
      title: "Нужен безопасный контекст",
      description:
        "Доступ к камере вне localhost доступен только по HTTPS. Используйте ручной ввод или откройте сайт по защищённому адресу.",
    };
  }

  if (
    normalized.includes("notsupported") ||
    normalized.includes("unsupported")
  ) {
    return {
      kind: "unsupported",
      title: "Камера не поддерживается",
      description:
        "Этот браузер не поддерживает доступ к камере. Введите код вручную.",
    };
  }

  return {
    kind: "unknown",
    title: "Не удалось запустить камеру",
    description:
      message.trim() ||
      "Разрешите доступ к камере или введите код вручную.",
  };
}

export function cameraStatusBadge(
  mode: "computer" | "phone",
  camera: "initializing" | "active" | CameraFailureKind | "idle",
): { label: string; tone: "ok" | "warn" | "muted" } {
  if (mode === "phone") {
    return { label: "Телефон", tone: "muted" };
  }
  if (camera === "active") return { label: "Камера активна", tone: "ok" };
  if (camera === "initializing") return { label: "Подключение…", tone: "muted" };
  if (camera === "permission-denied" || camera === "device-busy" || camera === "insecure") {
    return { label: "Нет камеры", tone: "warn" };
  }
  if (camera === "no-device" || camera === "unsupported" || camera === "unknown") {
    return { label: "Ручной ввод", tone: "warn" };
  }
  return { label: "Ручной ввод", tone: "muted" };
}
