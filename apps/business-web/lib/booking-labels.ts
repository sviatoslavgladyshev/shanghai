export function bookingStatusLabel(status: string): string {
  switch (status.toUpperCase()) {
    case "CONFIRMED":
      return "Подтверждено";
    case "COMPLETED":
      return "Завершено";
    case "PENDING":
      return "Ожидает";
    case "CANCELLED":
    case "CANCELLED_BY_CUSTOMER":
    case "REJECTED":
      return "Отменено";
    case "CHECKED_IN":
      return "Прибыл";
    default:
      return status;
  }
}

export function bookingStatusTone(status: string): string {
  switch (status.toUpperCase()) {
    case "PENDING":
      return "bg-amber-500/10 text-amber-700 border-amber-500/20";
    case "CONFIRMED":
      return "bg-emerald-500/10 text-emerald-700 border-emerald-500/20";
    case "CHECKED_IN":
      return "bg-sky-500/10 text-sky-700 border-sky-500/20";
    case "COMPLETED":
      return "bg-muted text-muted-foreground border-border";
    case "CANCELLED":
    case "CANCELLED_BY_CUSTOMER":
    case "REJECTED":
      return "bg-destructive/10 text-destructive border-destructive/20";
    default:
      return "bg-muted text-muted-foreground border-border";
  }
}
