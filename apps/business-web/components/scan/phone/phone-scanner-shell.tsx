"use client";

import { cn } from "@/lib/utils";

export function PhoneScannerShell({
  children,
  footer,
  className,
}: {
  children: React.ReactNode;
  footer?: React.ReactNode;
  className?: string;
}) {
  return (
    <main
      className={cn(
        "mx-auto flex min-h-[100dvh] w-full max-w-[520px] flex-col bg-background px-4 py-4 sm:px-5 sm:py-5",
        "pt-[max(1rem,env(safe-area-inset-top))] pb-[max(1rem,env(safe-area-inset-bottom))]",
        className,
      )}
    >
      <div className="flex min-h-0 flex-1 flex-col gap-4">{children}</div>
      {footer ? <div className="mt-4 shrink-0">{footer}</div> : null}
    </main>
  );
}
