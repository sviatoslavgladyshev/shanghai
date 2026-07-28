"use client";

import { useEffect, useMemo, useRef, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { format } from "date-fns";
import { MoreHorizontal, Search, UserPlus, Users } from "lucide-react";
import { PageHeader } from "@/components/shared/page-header";
import {
  EmptyState,
  ErrorState,
  InitialsAvatar,
  SegmentedControl,
  StatusBadge,
  TableSkeleton,
} from "@/components/shared/empty-state";
import {
  ConfirmActionDialog,
  FormDialog,
} from "@/components/shared/form-dialog";
import { roleLabel } from "@/components/workspace/role-labels";
import { Button, Card, Input, Label } from "@/components/ui";
import { PortalApiError, apiFetch } from "@/lib/api";
import { useBusiness, type BusinessRole } from "@/lib/business-context";
import { statusLabel, statusTone } from "@/lib/staff-labels";
import { dateFnsLocale, useLocale, useT } from "@/lib/i18n";
import { cn } from "@/lib/utils";

type Member = {
  userSub: string;
  email: string;
  displayName: string;
  role: string;
  status: string;
  createdAt: string;
};

type Invitation = {
  id: string;
  email: string;
  role: string;
  status: string;
  createdAt: string;
  expiresAt: string;
};

type TeamRow =
  | {
      kind: "member";
      id: string;
      email: string;
      displayName: string;
      role: string;
      status: string;
      since: string;
      member: Member;
    }
  | {
      kind: "invitation";
      id: string;
      email: string;
      displayName: string;
      role: string;
      status: "invited";
      since: string;
      invitation: Invitation;
    };

type RoleFilter = "all" | BusinessRole;
type StatusFilter = "all" | "active" | "invited" | "inactive";

type ConfirmKind =
  | { type: "disable"; member: Member }
  | { type: "enable"; member: Member }
  | { type: "remove"; member: Member }
  | { type: "revoke"; invitation: Invitation };

function canManageMembers(role?: string, permissions: string[] = []) {
  return (
    role === "owner" ||
    role === "admin" ||
    permissions.includes("*") ||
    permissions.includes("members.manage")
  );
}

function grantableRoles(role?: string): BusinessRole[] {
  if (role === "owner") return ["admin", "manager", "staff", "viewer"];
  return ["manager", "staff", "viewer"];
}

function invitationErrorMessage(error: unknown): string {
  if (
    error instanceof PortalApiError &&
    error.code === "SES_SANDBOX_RECIPIENT_NOT_VERIFIED"
  ) {
    return "Получатель должен быть подтверждён в SES (sandbox), прежде чем письмо дойдёт.";
  }
  return error instanceof Error ? error.message : String(error);
}

function ActionsMenu({
  items,
  label = "Действия",
}: {
  items: Array<{ label: string; onSelect: () => void; tone?: "danger" }>;
  label?: string;
}) {
  const [open, setOpen] = useState(false);
  const rootRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (!open) return;
    function onPointer(event: MouseEvent) {
      if (!rootRef.current?.contains(event.target as Node)) setOpen(false);
    }
    function onKey(event: KeyboardEvent) {
      if (event.key === "Escape") setOpen(false);
    }
    document.addEventListener("mousedown", onPointer);
    document.addEventListener("keydown", onKey);
    return () => {
      document.removeEventListener("mousedown", onPointer);
      document.removeEventListener("keydown", onKey);
    };
  }, [open]);

  if (items.length === 0) return null;

  return (
    <div ref={rootRef} className="relative">
      <Button
        type="button"
        variant="ghost"
        size="icon"
        className="h-9 w-9 rounded-xl"
        aria-label={label}
        aria-haspopup="menu"
        aria-expanded={open}
        onClick={() => setOpen((value) => !value)}
      >
        <MoreHorizontal className="h-4 w-4" aria-hidden />
      </Button>
      {open ? (
        <div
          role="menu"
          className="absolute right-0 z-30 mt-1 min-w-[12rem] overflow-hidden rounded-xl border border-border bg-card p-1 shadow-md"
        >
          {items.map((item) => (
            <button
              key={item.label}
              type="button"
              role="menuitem"
              className={cn(
                "flex w-full items-center rounded-lg px-2.5 py-2 text-left text-sm transition-colors hover:bg-muted",
                item.tone === "danger" ? "text-destructive" : "text-foreground",
              )}
              onClick={() => {
                setOpen(false);
                item.onSelect();
              }}
            >
              {item.label}
            </button>
          ))}
        </div>
      ) : null}
    </div>
  );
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
    role: BusinessRole;
    personalMessage: string;
  }>({
    email: "",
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
  }, [rows, search, roleFilter, statusFilter]);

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

  const confirmCopy =
    confirm?.type === "disable"
      ? {
          title: "Отключить доступ?",
          description: `${confirm.member.displayName || confirm.member.email} больше не сможет работать с этим бизнесом, пока доступ не включат снова.`,
          confirmLabel: "Отключить",
          destructive: true,
        }
      : confirm?.type === "enable"
        ? {
            title: "Включить доступ?",
            description: `Восстановить доступ для ${confirm.member.displayName || confirm.member.email}.`,
            confirmLabel: "Включить",
            destructive: false,
          }
        : confirm?.type === "remove"
          ? {
              title: "Удалить сотрудника?",
              description: `${confirm.member.displayName || confirm.member.email} будет удалён из команды. Это действие нельзя отменить.`,
              confirmLabel: "Удалить",
              destructive: true,
            }
          : confirm?.type === "revoke"
            ? {
                title: "Отозвать приглашение?",
                description: `Приглашение для ${confirm.invitation.email} будет отозвано.`,
                confirmLabel: "Отозвать",
                destructive: true,
              }
            : null;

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

      <Card className="overflow-hidden rounded-2xl border-border shadow-sm">
        <div className="space-y-3 border-b border-border p-3 sm:p-4">
          <div className="relative w-full lg:max-w-[340px]">
            <Search
              className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground"
              aria-hidden
            />
            <Input
              value={search}
              onChange={(event) => setSearch(event.target.value)}
              placeholder="Поиск по имени или email"
              className="h-11 rounded-xl pl-9"
              aria-label="Поиск сотрудников"
            />
          </div>
          <div className="flex flex-col gap-3 lg:flex-row lg:items-center lg:justify-between">
            <SegmentedControl
              value={roleFilter}
              onChange={setRoleFilter}
              className="w-full overflow-x-auto"
              options={[
                { id: "all", label: "Все роли" },
                { id: "owner", label: roleLabel("owner", locale) },
                { id: "admin", label: roleLabel("admin", locale) },
                { id: "manager", label: roleLabel("manager", locale) },
                { id: "staff", label: roleLabel("staff", locale) },
                { id: "viewer", label: roleLabel("viewer", locale) },
              ]}
            />
            <SegmentedControl
              value={statusFilter}
              onChange={setStatusFilter}
              className="w-full overflow-x-auto sm:w-auto"
              options={[
                { id: "all", label: "Все" },
                { id: "active", label: "Активные" },
                { id: "invited", label: "Приглашены" },
                { id: "inactive", label: "Отключены" },
              ]}
            />
          </div>
        </div>

        {isLoading ? <TableSkeleton /> : null}

        {isError ? (
          <div className="p-4">
            <ErrorState
              message={errorMessage}
              onRetry={() => {
                void membersQuery.refetch();
                if (canManage) void invitationsQuery.refetch();
              }}
            />
          </div>
        ) : null}

        {!isLoading && !isError && emptyTeam ? (
          <EmptyState
            icon={Users}
            title="Пока никого нет"
            description="Пригласите первого сотрудника, чтобы вместе вести бронирования и каталог."
            actionLabel={canManage ? "Пригласить сотрудника" : undefined}
            onAction={
              canManage
                ? () => {
                    setInviteOpen(true);
                  }
                : undefined
            }
          />
        ) : null}

        {!isLoading &&
        !isError &&
        !emptyTeam &&
        filtered.length === 0 ? (
          <EmptyState
            icon={Search}
            title="Ничего не найдено"
            description="Измените фильтры или поисковый запрос."
            actionLabel={hasFilters ? "Сбросить фильтры" : undefined}
            onAction={
              hasFilters
                ? () => {
                    setSearch("");
                    setRoleFilter("all");
                    setStatusFilter("all");
                  }
                : undefined
            }
          />
        ) : null}

        {!isLoading && !isError && filtered.length > 0 ? (
          <>
            <div className="hidden overflow-x-auto md:block">
              <table className="w-full min-w-[720px] border-collapse text-left text-sm">
                <thead>
                  <tr className="border-b border-border text-xs uppercase tracking-wide text-muted-foreground">
                    <th className="px-4 py-3 font-medium">Сотрудник</th>
                    <th className="px-4 py-3 font-medium">Роль</th>
                    <th className="px-4 py-3 font-medium">Статус</th>
                    <th className="px-4 py-3 font-medium">С</th>
                    <th className="px-4 py-3 font-medium">
                      <span className="sr-only">Действия</span>
                    </th>
                  </tr>
                </thead>
                <tbody>
                  {filtered.map((row) => (
                    <tr
                      key={`${row.kind}-${row.id}`}
                      className="border-b border-border last:border-0"
                    >
                      <td className="px-4 py-3">
                        <div className="flex items-center gap-3">
                          <InitialsAvatar name={row.displayName} size="sm" />
                          <div className="min-w-0">
                            <div className="truncate font-medium text-foreground">
                              {row.displayName}
                            </div>
                            <div className="truncate text-xs text-muted-foreground">
                              {row.email}
                            </div>
                          </div>
                        </div>
                      </td>
                      <td className="px-4 py-3">
                        <StatusBadge>{roleLabel(row.role, locale)}</StatusBadge>
                      </td>
                      <td className="px-4 py-3">
                        <StatusBadge tone={statusTone(row.status)}>
                          {statusLabel(row.status)}
                        </StatusBadge>
                      </td>
                      <td className="px-4 py-3 text-muted-foreground">
                        {format(new Date(row.since), "d MMM yyyy", {
                          locale: dateFnsLocale(locale),
                        })}
                      </td>
                      <td className="px-4 py-3 text-right">
                        <ActionsMenu items={rowActions(row)} />
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>

            <div className="space-y-2 p-3 md:hidden">
              {filtered.map((row) => (
                <article
                  key={`${row.kind}-${row.id}`}
                  className="rounded-xl border border-border p-4"
                >
                  <div className="flex items-start justify-between gap-3">
                    <div className="flex min-w-0 items-center gap-3">
                      <InitialsAvatar name={row.displayName} />
                      <div className="min-w-0">
                        <h2 className="m-0 truncate text-base font-semibold">
                          {row.displayName}
                        </h2>
                        <p className="m-0 mt-0.5 truncate text-sm text-muted-foreground">
                          {row.email}
                        </p>
                      </div>
                    </div>
                    <ActionsMenu items={rowActions(row)} />
                  </div>
                  <div className="mt-3 flex flex-wrap items-center gap-2">
                    <StatusBadge>{roleLabel(row.role, locale)}</StatusBadge>
                    <StatusBadge tone={statusTone(row.status)}>
                      {statusLabel(row.status)}
                    </StatusBadge>
                    <span className="text-xs text-muted-foreground">
                      с{" "}
                      {format(new Date(row.since), "d MMM yyyy", {
                        locale: dateFnsLocale(locale),
                      })}
                    </span>
                  </div>
                </article>
              ))}
            </div>
          </>
        ) : null}
      </Card>

      {actionError ? (
        <p className="m-0 text-sm text-destructive" role="alert">
          {actionError}
        </p>
      ) : null}

      <FormDialog
        open={inviteOpen}
        onClose={() => {
          if (inviteMutation.isPending) return;
          setInviteOpen(false);
        }}
        title="Пригласить сотрудника"
        description="Отправим письмо со ссылкой для присоединения к бизнесу."
        footer={
          <>
            <Button
              type="button"
              variant="outline"
              className="h-10 w-auto"
              onClick={() => setInviteOpen(false)}
              disabled={inviteMutation.isPending}
            >
              Отмена
            </Button>
            <Button
              type="button"
              className="h-10 w-auto"
              disabled={inviteMutation.isPending}
              onClick={() => {
                setInviteError("");
                const email = inviteForm.email.trim().toLowerCase();
                if (!email || !email.includes("@")) {
                  setInviteError("Укажите корректный email.");
                  return;
                }
                inviteMutation.mutate({
                  email,
                  role: inviteForm.role,
                  personalMessage: inviteForm.personalMessage.trim(),
                });
              }}
            >
              {inviteMutation.isPending ? "Отправляем…" : "Отправить"}
            </Button>
          </>
        }
      >
        <div className="space-y-4">
          <div className="space-y-2">
            <Label htmlFor="invite-email">Email</Label>
            <Input
              id="invite-email"
              type="email"
              value={inviteForm.email}
              onChange={(event) =>
                setInviteForm((prev) => ({
                  ...prev,
                  email: event.target.value,
                }))
              }
              className="h-11 rounded-xl"
              placeholder="name@example.com"
              autoComplete="email"
            />
          </div>
          <div className="space-y-2">
            <Label htmlFor="invite-role">Роль</Label>
            <select
              id="invite-role"
              className="input h-11 w-full rounded-xl border border-border bg-background px-3 text-sm"
              value={inviteForm.role}
              onChange={(event) =>
                setInviteForm((prev) => ({
                  ...prev,
                  role: event.target.value as BusinessRole,
                }))
              }
            >
              {grantable.map((role) => (
                <option key={role} value={role}>
                  {roleLabel(role, locale)}
                </option>
              ))}
            </select>
          </div>
          <div className="space-y-2">
            <Label htmlFor="invite-message">Личное сообщение</Label>
            <textarea
              id="invite-message"
              className="input min-h-[96px] w-full rounded-xl border border-border bg-background px-3 py-2 text-sm"
              value={inviteForm.personalMessage}
              onChange={(event) =>
                setInviteForm((prev) => ({
                  ...prev,
                  personalMessage: event.target.value,
                }))
              }
              rows={3}
              placeholder="Необязательно"
            />
          </div>
          {inviteError ? (
            <p className="m-0 text-sm text-destructive">{inviteError}</p>
          ) : null}
        </div>
      </FormDialog>

      <FormDialog
        open={!!editMember}
        onClose={() => {
          if (memberAction.isPending) return;
          setEditMember(null);
        }}
        title="Изменить роль"
        description={
          editMember
            ? `Новая роль для ${editMember.displayName || editMember.email}`
            : undefined
        }
        footer={
          <>
            <Button
              type="button"
              variant="outline"
              className="h-10 w-auto"
              onClick={() => setEditMember(null)}
              disabled={memberAction.isPending}
            >
              Отмена
            </Button>
            <Button
              type="button"
              className="h-10 w-auto"
              disabled={memberAction.isPending || !editMember}
              onClick={() => {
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
            >
              {memberAction.isPending ? "Сохраняем…" : "Сохранить"}
            </Button>
          </>
        }
      >
        <div className="space-y-2">
          <Label htmlFor="edit-role">Роль</Label>
          <select
            id="edit-role"
            className="input h-11 w-full rounded-xl border border-border bg-background px-3 text-sm"
            value={editRole}
            onChange={(event) =>
              setEditRole(event.target.value as BusinessRole)
            }
          >
            {grantable.map((role) => (
              <option key={role} value={role}>
                {roleLabel(role, locale)}
              </option>
            ))}
          </select>
          {editError ? (
            <p className="m-0 text-sm text-destructive">{editError}</p>
          ) : null}
        </div>
      </FormDialog>

      {confirmCopy ? (
        <ConfirmActionDialog
          open={!!confirm}
          onClose={() => {
            if (confirmBusy()) return;
            setConfirm(null);
            setActionError("");
          }}
          onConfirm={runConfirm}
          title={confirmCopy.title}
          description={confirmCopy.description}
          confirmLabel={confirmCopy.confirmLabel}
          busy={confirmBusy()}
          destructive={confirmCopy.destructive}
        />
      ) : null}
    </div>
  );
}
