"use client";

import { useEffect, useRef, useState } from "react";
import { Check, Copy, MoreHorizontal } from "lucide-react";
import { Button } from "@/components/ui";
import { Tooltip } from "@/components/ui/collapsible";
import type { Booking } from "@/lib/api";
import { cn } from "@/lib/utils";

export function bookingPrimaryAction(status: string): {
  label: string;
  nextStatus: string;
} | null {
  const value = status.toUpperCase();
  if (value === "PENDING") return { label: "Подтвердить", nextStatus: "CONFIRMED" };
  if (value === "CONFIRMED") return { label: "Отметить прибытие", nextStatus: "CHECKED_IN" };
  if (value === "CHECKED_IN") return { label: "Завершить", nextStatus: "COMPLETED" };
  return null;
}

export function CopyBookingCode({ code }: { code: string }) {
  const [copied, setCopied] = useState(false);

  return (
    <Tooltip label="Скопировать код" side="top">
      <button
        type="button"
        className="inline-flex h-8 items-center gap-1.5 rounded-lg px-1.5 font-mono text-xs text-muted-foreground transition-colors hover:bg-muted hover:text-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring/30"
        aria-label={`Скопировать код ${code}`}
        onClick={async (event) => {
          event.stopPropagation();
          try {
            await navigator.clipboard.writeText(code);
            setCopied(true);
            window.setTimeout(() => setCopied(false), 1200);
          } catch {
            // ignore clipboard failures
          }
        }}
      >
        <span>{code}</span>
        {copied ? (
          <Check className="h-3.5 w-3.5 text-emerald-600" aria-hidden />
        ) : (
          <Copy className="h-3.5 w-3.5" aria-hidden />
        )}
      </button>
    </Tooltip>
  );
}

export function BookingActionsMenu({
  booking,
  enabled,
  onStatusChange,
  onOpen,
  onReject,
}: {
  booking: Booking;
  enabled?: boolean;
  onStatusChange: (status: string) => void;
  onOpen: () => void;
  onReject?: () => void;
}) {
  const [open, setOpen] = useState(false);
  const rootRef = useRef<HTMLDivElement>(null);
  const status = booking.status.toUpperCase();

  useEffect(() => {
    if (!open) return;
    function onPointer(event: MouseEvent) {
      if (!rootRef.current?.contains(event.target as Node)) setOpen(false);
    }
    function onKey(event: KeyboardEvent) {
      if (event.key === "Escape") setOpen(false);
    }
    document.addEventListener("mousedown", onPointer);
    document.addEventListener("keydown", onKey);
    return () => {
      document.removeEventListener("mousedown", onPointer);
      document.removeEventListener("keydown", onKey);
    };
  }, [open]);

  const items: Array<{ label: string; onSelect: () => void; tone?: "danger" }> = [
    { label: "Открыть", onSelect: onOpen },
  ];

  if (enabled && status === "PENDING") {
    items.push({ label: "Подтвердить", onSelect: () => onStatusChange("CONFIRMED") });
    if (onReject) {
      items.push({ label: "Отклонить", onSelect: onReject, tone: "danger" });
    }
  }
  if (enabled && status === "CONFIRMED") {
    items.push({
      label: "Отметить прибытие",
      onSelect: () => onStatusChange("CHECKED_IN"),
    });
  }
  if (enabled && status === "CHECKED_IN") {
    items.push({ label: "Завершить", onSelect: () => onStatusChange("COMPLETED") });
  }
  if (enabled && (status === "PENDING" || status === "CONFIRMED")) {
    items.push({
      label: "Отменить",
      onSelect: () => onStatusChange("CANCELLED"),
      tone: "danger",
    });
  }
  items.push({
    label: "Скопировать код",
    onSelect: () => {
      void navigator.clipboard.writeText(booking.confirmation_code);
    },
  });

  return (
    <div ref={rootRef} className="relative" onClick={(event) => event.stopPropagation()}>
      <Button
        type="button"
        variant="ghost"
        size="icon"
        className="h-9 w-9 rounded-xl"
        aria-label="Действия с бронированием"
        aria-haspopup="menu"
        aria-expanded={open}
        onClick={() => setOpen((value) => !value)}
      >
        <MoreHorizontal className="h-4 w-4" aria-hidden />
      </Button>
      {open ? (
        <div
          role="menu"
          className="absolute right-0 z-30 mt-1 min-w-[12rem] overflow-hidden rounded-xl border border-border bg-card p-1 shadow-md"
        >
          {items.map((item) => (
            <button
              key={item.label}
              type="button"
              role="menuitem"
              className={cn(
                "flex w-full items-center rounded-lg px-2.5 py-2 text-left text-sm transition-colors hover:bg-muted",
                item.tone === "danger" ? "text-destructive" : "text-foreground",
              )}
              onClick={() => {
                setOpen(false);
                item.onSelect();
              }}
            >
              {item.label}
            </button>
          ))}
        </div>
      ) : null}
    </div>
  );
}
