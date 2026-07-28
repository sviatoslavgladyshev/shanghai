"use client";

import { DashboardShell } from "@/components/dashboard-shell";
import { StaffPanel } from "@/components/staff/staff-panel";
import { useAuth } from "@/lib/auth-context";

/** Deep link /settings/team renders the same StaffPanel as /staff. */
export default function TeamSettingsPage() {
  const auth = useAuth();
  const enabled = auth.isAuthenticated && !auth.isLoading;
  return (
    <DashboardShell>
      <StaffPanel enabled={enabled} />
    </DashboardShell>
  );
}
