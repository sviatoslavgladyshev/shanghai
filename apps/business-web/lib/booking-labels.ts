export function bookingStatusLabel(status?: string | null): string {
  if (!status) return "—";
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
      return "Гость прибыл";
    case "NO_SHOW":
      return "Неявка";
    default:
      return status;
  }
}

export function bookingStatusTone(status?: string | null): string {
  if (!status) return "bg-muted text-muted-foreground border-border";
  switch (status.toUpperCase()) {
    case "PENDING":
      return "bg-amber-500/10 text-amber-700 border-amber-500/20 dark:text-amber-300";
    case "CONFIRMED":
      return "bg-emerald-500/10 text-emerald-700 border-emerald-500/20 dark:text-emerald-300";
    case "CHECKED_IN":
      return "bg-sky-500/10 text-sky-700 border-sky-500/20 dark:text-sky-300";
    case "COMPLETED":
      return "bg-muted text-muted-foreground border-border";
    case "CANCELLED":
    case "CANCELLED_BY_CUSTOMER":
    case "REJECTED":
      return "bg-destructive/10 text-destructive border-destructive/20";
    case "NO_SHOW":
      return "bg-destructive/10 text-destructive/80 border-destructive/20";
    default:
      return "bg-muted text-muted-foreground border-border";
  }
}

export const BOOKING_STATUS_FILTERS: Array<{ value: string; label: string }> = [
  { value: "", label: "Все статусы" },
  { value: "PENDING", label: "Ожидает подтверждения" },
  { value: "CONFIRMED", label: "Подтверждено" },
  { value: "CHECKED_IN", label: "Гость прибыл" },
  { value: "COMPLETED", label: "Завершено" },
  { value: "CANCELLED", label: "Отменено" },
  { value: "NO_SHOW", label: "Неявка" },
];

