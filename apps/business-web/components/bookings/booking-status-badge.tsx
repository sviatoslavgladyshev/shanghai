"use client";

import { Badge } from "@/components/ui";
import { bookingStatusLabel, bookingStatusTone } from "@/lib/booking-labels";
import { cn } from "@/lib/utils";

export function BookingStatusBadge({
  status,
  className,
}: {
  status: string;
  className?: string;
}) {
  return (
    <Badge
      className={cn(
        "rounded-full border px-2.5 py-0.5 text-xs font-medium",
        bookingStatusTone(status),
        className,
      )}
    >
      {bookingStatusLabel(status)}
    </Badge>
  );
}
