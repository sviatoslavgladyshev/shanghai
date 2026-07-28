"use client";

import { usePathname } from "next/navigation";
import { RouteContentSkeleton } from "@/components/loading/app-shell-skeleton";

export default function SectionLoading() {
  const pathname = usePathname();
  const variant = pathname.startsWith("/scan")
    ? "scanner"
    : pathname.startsWith("/overview")
      ? "overview"
      : pathname.startsWith("/settings")
        ? "form"
        : pathname.startsWith("/bookings") ||
            pathname.startsWith("/calendar") ||
            pathname.startsWith("/customers")
          ? "table"
          : "generic";

  return <RouteContentSkeleton variant={variant} />;
}
