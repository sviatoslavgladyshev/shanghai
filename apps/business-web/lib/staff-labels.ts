export type StaffStatus = "active" | "inactive" | "invited" | "pending";

export function statusLabel(status: string): string {
  switch (status.toLowerCase()) {
    case "active":
      return "Активен";
    case "inactive":
      return "Доступ отключён";
    case "invited":
    case "pending":
      return "Приглашение отправлено";
    default:
      return status || "—";
  }
}

export function statusTone(
  status: string,
): "neutral" | "success" | "warning" | "danger" | "info" {
  switch (status.toLowerCase()) {
    case "active":
      return "success";
    case "inactive":
      return "neutral";
    case "invited":
    case "pending":
      return "warning";
    default:
      return "info";
  }
}
