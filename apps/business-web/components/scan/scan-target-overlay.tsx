"use client";

import { cn } from "@/lib/utils";

export function ScanTargetOverlay({ className }: { className?: string }) {
  return (
    <div
      className={cn(
        "pointer-events-none absolute inset-0 z-10 flex items-center justify-center",
        className,
      )}
      aria-hidden
    >
      <div className="absolute inset-0 bg-black/25" />
      <div className="relative aspect-square w-[min(66%,270px)] min-w-[180px] max-w-[270px] rounded-[28px]">
        <div className="absolute inset-0 rounded-[28px] shadow-[0_0_0_9999px_rgba(0,0,0,0.28)]" />
        <span className="absolute left-0 top-0 h-9 w-9 rounded-tl-[22px] border-l-[3px] border-t-[3px] border-white shadow-sm" />
        <span className="absolute right-0 top-0 h-9 w-9 rounded-tr-[22px] border-r-[3px] border-t-[3px] border-white shadow-sm" />
        <span className="absolute bottom-0 left-0 h-9 w-9 rounded-bl-[22px] border-b-[3px] border-l-[3px] border-white shadow-sm" />
        <span className="absolute bottom-0 right-0 h-9 w-9 rounded-br-[22px] border-b-[3px] border-r-[3px] border-white shadow-sm" />
        <span className="scan-line absolute left-[10%] right-[10%] top-[18%] h-px bg-white/50" />
      </div>
    </div>
  );
}
