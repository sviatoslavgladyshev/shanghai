"use client";

import { useMemo, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { UserPlus } from "lucide-react";
import {
  EditStaffRoleDialog,
  InviteStaffDialog,
  StaffConfirmDialog,
} from "@/components/staff/staff-dialogs";
import { StaffListSection } from "@/components/staff/staff-list";
import type {
  ConfirmKind,
  Invitation,
  Member,
  RoleFilter,
  StatusFilter,
  TeamRow,
} from "@/components/staff/staff-types";
import { PageHeader } from "@/components/shared/page-header";
import { roleLabel } from "@/components/workspace/role-labels";
import { Button, Card } from "@/components/ui";
import { PortalApiError, apiFetch } from "@/lib/api";
import { authFacingMessage } from "@/lib/auth-utils";
import { useBusiness, type BusinessRole } from "@/lib/business-context";
import { canManageMembers, grantableRoles } from "@/lib/permissions";
import { useLocale, useT } from "@/lib/i18n";

function invitationErrorMessage(error: unknown): string {
  if (
    error instanceof PortalApiError &&
    (error.code === "SES_SANDBOX_RECIPIENT_NOT_VERIFIED" ||
      error.code === "SES_MESSAGE_REJECTED")
  ) {
    return "Не удалось отправить письмо на этот адрес. Проверьте email и попробуйте снова.";
  }
  if (error instanceof PortalApiError) {
    return authFacingMessage(error.message);
  }
  return error instanceof Error
    ? authFacingMessage(error.message)
    : authFacingMessage(String(error));
}

export function StaffPanel({ enabled }: { enabled: boolean }) {
  const { locale } = useLocale();
  const t = useT();
  const business = useBusiness();
  const businessId = business.activeBusinessId;
  const canManage = canManageMembers(business.role, business.permissions);
  const canWrite = canManage;
  const grantable = grantableRoles(business.role);
  const qc = useQueryClient();

  const [search, setSearch] = useState("");
  const [roleFilter, setRoleFilter] = useState<RoleFilter>("all");
  const [statusFilter, setStatusFilter] = useState<StatusFilter>("all");
  const [inviteOpen, setInviteOpen] = useState(false);
  const [inviteForm, setInviteForm] = useState<{
    email: string;
    firstName: string;
    role: BusinessRole;
    personalMessage: string;
  }>({
    email: "",
    firstName: "",
    role: grantable[0] ?? "staff",
    personalMessage: "",
  });
  const [inviteError, setInviteError] = useState("");
  const [editMember, setEditMember] = useState<Member | null>(null);
  const [editRole, setEditRole] = useState<BusinessRole>("staff");
  const [editError, setEditError] = useState("");
  const [confirm, setConfirm] = useState<ConfirmKind | null>(null);
  const [actionError, setActionError] = useState("");

  const membersQuery = useQuery({
    queryKey: ["business", businessId, "members"],
    queryFn: () =>
      apiFetch<Member[]>(`/businesses/${businessId}/members`),
    enabled: enabled && !!businessId,
  });

  const invitationsQuery = useQuery({
    queryKey: ["business", businessId, "invitations"],
    queryFn: () =>
      apiFetch<Invitation[]>(`/businesses/${businessId}/invitations`),
    enabled: enabled && !!businessId && canManage,
  });

  const refresh = () =>
    Promise.all([
      qc.invalidateQueries({ queryKey: ["business", businessId, "members"] }),
      qc.invalidateQueries({
        queryKey: ["business", businessId, "invitations"],
      }),
    ]);

  const inviteMutation = useMutation({
    mutationFn: (body: {
      email: string;
      firstName?: string;
      role: string;
      personalMessage: string;
    }) =>
      apiFetch(`/businesses/${businessId}/invitations`, {
        method: "POST",
        body: JSON.stringify(body),
      }),
    onSuccess: async () => {
      setInviteOpen(false);
      setInviteForm({
        email: "",
        firstName: "",
        role: grantable[0] ?? "staff",
        personalMessage: "",
      });
      setInviteError("");
      await refresh();
    },
    onError: (error) => setInviteError(invitationErrorMessage(error)),
  });

  const invitationAction = useMutation({
    mutationFn: ({
      id,
      action,
    }: {
      id: string;
      action: "resend" | "revoke";
    }) =>
      apiFetch(`/businesses/${businessId}/invitations/${id}/${action}`, {
        method: "POST",
        body: JSON.stringify({
          reason:
            action === "revoke"
              ? "Revoked by business administrator"
              : "Resent by business administrator",
        }),
      }),
    onSuccess: async () => {
      setConfirm(null);
      setActionError("");
      await refresh();
    },
    onError: (error) => setActionError(invitationErrorMessage(error)),
  });

  const memberAction = useMutation({
    mutationFn: ({
      member,
      body,
      remove,
    }: {
      member: Member;
      body?: object;
      remove?: boolean;
    }) =>
      apiFetch(`/businesses/${businessId}/members/${member.userSub}`, {
        method: remove ? "DELETE" : "PATCH",
        body: JSON.stringify(body),
      }),
    onSuccess: async () => {
      setConfirm(null);
      setEditMember(null);
      setEditError("");
      setActionError("");
      await refresh();
    },
    onError: (error) => {
      const message =
        error instanceof Error ? error.message : String(error);
      if (editMember) setEditError(message);
      else setActionError(message);
    },
  });

  const members = membersQuery.data ?? [];
  const pendingInvitations = (invitationsQuery.data ?? []).filter(
    (row) => row.status === "pending",
  );

  const rows = useMemo<TeamRow[]>(() => {
    const memberRows: TeamRow[] = members.map((member) => ({
      kind: "member",
      id: member.userSub,
      email: member.email,
      displayName: member.displayName || member.email,
      role: member.role,
      status: member.status,
      since: member.createdAt,
      member,
    }));
    const inviteRows: TeamRow[] = pendingInvitations.map((invitation) => ({
      kind: "invitation",
      id: invitation.id,
      email: invitation.email,
      displayName: invitation.email,
      role: invitation.role,
      status: "invited" as const,
      since: invitation.createdAt,
      invitation,
    }));
    return [...memberRows, ...inviteRows].sort(
      (a, b) => new Date(b.since).getTime() - new Date(a.since).getTime(),
    );
  }, [members, pendingInvitations]);

  const filtered = useMemo(() => {
    const needle = search.trim().toLowerCase();
    return rows.filter((row) => {
      if (needle) {
        const haystack =
          `${row.displayName} ${row.email} ${roleLabel(row.role, locale)}`.toLowerCase();
        if (!haystack.includes(needle)) return false;
      }
      if (roleFilter !== "all" && row.role !== roleFilter) return false;
      if (statusFilter === "invited") {
        if (row.status !== "invited" && row.status !== "pending") return false;
      } else if (statusFilter !== "all" && row.status !== statusFilter) {
        return false;
      }
      return true;
    });
  }, [rows, search, roleFilter, statusFilter, locale]);

  const summary = useMemo(() => {
    const active = members.filter((m) => m.status === "active").length;
    const invited = pendingInvitations.length;
    return {
      total: members.length + invited,
      active,
      invited,
    };
  }, [members, pendingInvitations]);

  const isLoading =
    membersQuery.isLoading || (canManage && invitationsQuery.isLoading);
  const isError = membersQuery.isError || invitationsQuery.isError;
  const errorMessage =
    (membersQuery.error instanceof Error
      ? membersQuery.error.message
      : null) ||
    (invitationsQuery.error instanceof Error
      ? invitationsQuery.error.message
      : null) ||
    "Не удалось загрузить команду.";

  const hasFilters = Boolean(
    search.trim() || roleFilter !== "all" || statusFilter !== "all",
  );
  const emptyTeam = members.length === 0 && pendingInvitations.length === 0;

  function rowActions(row: TeamRow) {
    if (!canManage) return [];
    if (row.kind === "invitation") {
      return [
        {
          label: "Отправить снова",
          onSelect: () =>
            invitationAction.mutate({
              id: row.invitation.id,
              action: "resend",
            }),
        },
        {
          label: "Отозвать",
          onSelect: () =>
            setConfirm({ type: "revoke", invitation: row.invitation }),
          tone: "danger" as const,
        },
      ];
    }
    if (row.member.role === "owner") return [];
    const items: Array<{
      label: string;
      onSelect: () => void;
      tone?: "danger";
    }> = [];
    if (canWrite) {
      items.push({
        label: "Изменить роль",
        onSelect: () => {
          setEditMember(row.member);
          setEditRole(
            (grantable.includes(row.member.role as BusinessRole)
              ? row.member.role
              : grantable[0]) as BusinessRole,
          );
          setEditError("");
        },
      });
      if (row.member.status === "active") {
        items.push({
          label: "Отключить доступ",
          onSelect: () => setConfirm({ type: "disable", member: row.member }),
        });
      } else {
        items.push({
          label: "Включить доступ",
          onSelect: () => setConfirm({ type: "enable", member: row.member }),
        });
      }
      items.push({
        label: "Удалить",
        onSelect: () => setConfirm({ type: "remove", member: row.member }),
        tone: "danger",
      });
    }
    return items;
  }

  function confirmBusy() {
    return memberAction.isPending || invitationAction.isPending;
  }

  function runConfirm() {
    if (!confirm) return;
    if (confirm.type === "revoke") {
      invitationAction.mutate({
        id: confirm.invitation.id,
        action: "revoke",
      });
      return;
    }
    if (confirm.type === "remove") {
      memberAction.mutate({
        member: confirm.member,
        remove: true,
        body: { reason: "Removed in team settings" },
      });
      return;
    }
    memberAction.mutate({
      member: confirm.member,
      body: {
        status: confirm.type === "disable" ? "inactive" : "active",
        reason: "Membership status changed in team settings",
      },
    });
  }

  return (
    <div className="space-y-5">
      <PageHeader
        title={t("pages.staff.title")}
        description={t("pages.staff.subtitle")}
        actions={
          canManage ? (
            <Button
              type="button"
              className="h-10 w-auto gap-2 rounded-xl"
              onClick={() => {
                setInviteError("");
                setInviteForm({
                  email: "",
                  firstName: "",
                  role: grantable[0] ?? "staff",
                  personalMessage: "",
                });
                setInviteOpen(true);
              }}
            >
              <UserPlus className="h-4 w-4" aria-hidden />
              Пригласить сотрудника
            </Button>
          ) : null
        }
      />

      <div className="grid grid-cols-3 gap-3">
        {[
          { label: "Всего", value: summary.total },
          { label: "Активные", value: summary.active },
          { label: "Ожидают", value: summary.invited },
        ].map((item) => (
          <Card
            key={item.label}
            className="rounded-2xl border-border px-4 py-3 shadow-sm"
          >
            <p className="m-0 text-xs text-muted-foreground">{item.label}</p>
            <p className="m-0 mt-1 text-xl font-semibold tabular-nums">
              {item.value}
            </p>
          </Card>
        ))}
      </div>

      <StaffListSection
        search={search}
        roleFilter={roleFilter}
        statusFilter={statusFilter}
        filtered={filtered}
        isLoading={isLoading}
        isError={isError}
        errorMessage={errorMessage}
        emptyTeam={emptyTeam}
        hasFilters={hasFilters}
        canManage={canManage}
        onSearchChange={setSearch}
        onRoleFilterChange={setRoleFilter}
        onStatusFilterChange={setStatusFilter}
        onRetry={() => {
          void membersQuery.refetch();
          if (canManage) void invitationsQuery.refetch();
        }}
        onInvite={() => setInviteOpen(true)}
        onClearFilters={() => {
          setSearch("");
          setRoleFilter("all");
          setStatusFilter("all");
        }}
        rowActions={rowActions}
      />

      {actionError ? (
        <p className="m-0 text-sm text-destructive" role="alert">
          {actionError}
        </p>
      ) : null}

      <InviteStaffDialog
        open={inviteOpen}
        pending={inviteMutation.isPending}
        error={inviteError}
        form={inviteForm}
        grantable={grantable}
        onClose={() => setInviteOpen(false)}
        onChange={setInviteForm}
        onSubmit={() => {
          setInviteError("");
          const email = inviteForm.email.trim().toLowerCase();
          if (!email || !email.includes("@")) {
            setInviteError("Укажите корректный email.");
            return;
          }
          inviteMutation.mutate({
            email,
            firstName: inviteForm.firstName.trim() || undefined,
            role: inviteForm.role,
            personalMessage: inviteForm.personalMessage.trim(),
          });
        }}
      />

      <EditStaffRoleDialog
        member={editMember}
        role={editRole}
        grantable={grantable}
        pending={memberAction.isPending}
        error={editError}
        onClose={() => setEditMember(null)}
        onRoleChange={setEditRole}
        onSubmit={() => {
          if (!editMember) return;
          setEditError("");
          memberAction.mutate({
            member: editMember,
            body: {
              role: editRole,
              reason: "Role changed in team settings",
            },
          });
        }}
      />

      <StaffConfirmDialog
        confirm={confirm}
        busy={confirmBusy()}
        onClose={() => {
          setConfirm(null);
          setActionError("");
        }}
        onConfirm={runConfirm}
      />
    </div>
  );
}
