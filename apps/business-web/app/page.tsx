"use client";

import { DashboardShell } from "@/components/dashboard-shell";
import { SectionClient } from "./[section]/section-client";

/** Root is the overview dashboard — no client redirect hop. */
export default function Home() {
  return (
    <DashboardShell>
      <SectionClient section="overview" />
    </DashboardShell>
  );
}
