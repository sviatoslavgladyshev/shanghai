"use client";

import * as React from "react";
import { cn } from "@/lib/utils";

export function Collapsible({
  open,
  children,
}: {
  open: boolean;
  children: React.ReactNode;
}) {
  return (
    <div data-state={open ? "open" : "closed"} className="grid">
      {children}
    </div>
  );
}

export function CollapsibleTrigger({
  className,
  ...props
}: React.ButtonHTMLAttributes<HTMLButtonElement>) {
  return (
    <button
      type="button"
      className={cn(
        "flex w-full items-center gap-2 rounded-lg px-2.5 py-2 text-left text-sm font-medium text-muted-foreground transition-colors duration-150 hover:bg-muted hover:text-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring/30",
        className,
      )}
      {...props}
    />
  );
}

export function CollapsibleContent({
  open,
  className,
  children,
}: {
  open: boolean;
  className?: string;
  children: React.ReactNode;
}) {
  if (!open) return null;
  return <div className={cn("mt-1 space-y-0.5", className)}>{children}</div>;
}

export function Tooltip({
  label,
  children,
  side = "right",
}: {
  label: string;
  children: React.ReactNode;
  side?: "right" | "top";
}) {
  return (
    <span className="group/tooltip relative inline-flex">
      {children}
      <span
        role="tooltip"
        className={cn(
          "pointer-events-none absolute z-50 hidden whitespace-nowrap rounded-md border border-border bg-card px-2 py-1 text-xs text-foreground shadow-md group-hover/tooltip:block group-focus-within/tooltip:block",
          side === "right" && "left-[calc(100%+10px)] top-1/2 -translate-y-1/2",
          side === "top" && "bottom-[calc(100%+8px)] left-1/2 -translate-x-1/2",
        )}
      >
        {label}
      </span>
    </span>
  );
}
