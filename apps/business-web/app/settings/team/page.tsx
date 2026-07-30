"use client";

import { useEffect } from "react";
import { useRouter } from "next/navigation";
import { DashboardShell } from "@/components/dashboard-shell";
import { ErrorState } from "@/components/shared/empty-state";
import { StaffPanel } from "@/components/staff/staff-panel";
import { useAuth } from "@/lib/auth-context";
import { useBusiness } from "@/lib/business-context";
import { canManageMembers } from "@/lib/permissions";

/** Deep link /settings/team renders the same StaffPanel as /staff. */
export default function TeamSettingsPage() {
  const auth = useAuth();
  const business = useBusiness();
  const router = useRouter();
  const enabled = auth.isAuthenticated && !auth.isLoading;
  const allowed =
    business.isLoading ||
    canManageMembers(business.role, business.permissions);

  useEffect(() => {
    if (business.isLoading || allowed) return;
    router.replace("/settings");
  }, [allowed, business.isLoading, router]);

  return (
    <DashboardShell>
      {!business.isLoading && !allowed ? (
        <ErrorState
          message="У вашей роли нет доступа к управлению командой."
          onRetry={() => router.replace("/settings")}
        />
      ) : (
        <StaffPanel enabled={enabled} />
      )}
    </DashboardShell>
  );
}
