"use client";

import Link from "next/link";
import { ArrowLeft } from "lucide-react";
import { cn } from "@/lib/utils";

export function AuthBackLink({
  href,
  children,
  className,
}: {
  href: string;
  children: React.ReactNode;
  className?: string;
}) {
  return (
    <Link
      href={href}
      scroll={false}
      className={cn(
        "inline-flex items-center justify-center gap-2.5 text-sm font-semibold text-foreground underline-offset-4 outline-none transition-colors duration-150 hover:underline focus-visible:underline",
        className,
      )}
    >
      <ArrowLeft className="h-3.5 w-3.5 shrink-0" strokeWidth={2.25} aria-hidden />
      {children}
    </Link>
  );
}
