"use client";

import * as Tabs from "@radix-ui/react-tabs";
import { Camera, Smartphone } from "lucide-react";
import { cn } from "@/lib/utils";

export type ScannerMode = "computer" | "phone";

export function ScannerModeTabs({
  value,
  onValueChange,
  className,
}: {
  value: ScannerMode;
  onValueChange: (value: ScannerMode) => void;
  className?: string;
}) {
  return (
    <Tabs.Root
      value={value}
      onValueChange={(next) => onValueChange(next as ScannerMode)}
      className={cn("w-full max-w-[400px]", className)}
    >
      <Tabs.List
        aria-label="Источник сканирования"
        className="grid grid-cols-2 gap-1 rounded-xl bg-muted/50 p-1"
      >
        <Tabs.Trigger
          value="computer"
          className={cn(
            "inline-flex h-11 items-center justify-center gap-2 rounded-lg px-3 text-sm font-medium text-muted-foreground transition-colors duration-150",
            "hover:text-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring/30",
            "data-[state=active]:bg-background data-[state=active]:text-foreground data-[state=active]:shadow-sm",
          )}
        >
          <Camera className="h-4 w-4 shrink-0" aria-hidden />
          Камера
        </Tabs.Trigger>
        <Tabs.Trigger
          value="phone"
          className={cn(
            "inline-flex h-11 items-center justify-center gap-2 rounded-lg px-3 text-sm font-medium text-muted-foreground transition-colors duration-150",
            "hover:text-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring/30",
            "data-[state=active]:bg-background data-[state=active]:text-foreground data-[state=active]:shadow-sm",
          )}
        >
          <Smartphone className="h-4 w-4 shrink-0" aria-hidden />
          Телефон
        </Tabs.Trigger>
      </Tabs.List>
    </Tabs.Root>
  );
}
