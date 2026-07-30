"use client";

import { format } from "date-fns";
import { Search, Users } from "lucide-react";
import { StaffActionsMenu } from "@/components/staff/staff-actions-menu";
import type {
  RoleFilter,
  StatusFilter,
  TeamRow,
} from "@/components/staff/staff-types";
import {
  EmptyState,
  ErrorState,
  InitialsAvatar,
  SegmentedControl,
  StatusBadge,
  TableSkeleton,
} from "@/components/shared/empty-state";
import { roleLabel } from "@/components/workspace/role-labels";
import { Card, Input } from "@/components/ui";
import { statusLabel, statusTone } from "@/lib/staff-labels";
import { dateFnsLocale, useLocale } from "@/lib/i18n";

export function StaffListSection({
  search,
  roleFilter,
  statusFilter,
  filtered,
  isLoading,
  isError,
  errorMessage,
  emptyTeam,
  hasFilters,
  canManage,
  onSearchChange,
  onRoleFilterChange,
  onStatusFilterChange,
  onRetry,
  onInvite,
  onClearFilters,
  rowActions,
}: {
  search: string;
  roleFilter: RoleFilter;
  statusFilter: StatusFilter;
  filtered: TeamRow[];
  isLoading: boolean;
  isError: boolean;
  errorMessage: string;
  emptyTeam: boolean;
  hasFilters: boolean;
  canManage: boolean;
  onSearchChange: (value: string) => void;
  onRoleFilterChange: (value: RoleFilter) => void;
  onStatusFilterChange: (value: StatusFilter) => void;
  onRetry: () => void;
  onInvite: () => void;
  onClearFilters: () => void;
  rowActions: (
    row: TeamRow,
  ) => Array<{ label: string; onSelect: () => void; tone?: "danger" }>;
}) {
  const { locale } = useLocale();

  return (
    <Card className="overflow-hidden rounded-2xl border-border shadow-sm">
      <div className="space-y-3 border-b border-border p-3 sm:p-4">
        <div className="relative w-full lg:max-w-[340px]">
          <Search
            className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground"
            aria-hidden
          />
          <Input
            value={search}
            onChange={(event) => onSearchChange(event.target.value)}
            placeholder="Поиск по имени или email"
            className="h-11 rounded-xl pl-9"
            aria-label="Поиск сотрудников"
          />
        </div>
        <div className="flex flex-col gap-3 lg:flex-row lg:items-center lg:justify-between">
          <SegmentedControl
            value={roleFilter}
            onChange={onRoleFilterChange}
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
            onChange={onStatusFilterChange}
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
          <ErrorState message={errorMessage} onRetry={onRetry} />
        </div>
      ) : null}

      {!isLoading && !isError && emptyTeam ? (
        <EmptyState
          icon={Users}
          title="Пока никого нет"
          description="Пригласите первого сотрудника, чтобы вместе вести бронирования и каталог."
          actionLabel={canManage ? "Пригласить сотрудника" : undefined}
          onAction={canManage ? onInvite : undefined}
        />
      ) : null}

      {!isLoading && !isError && !emptyTeam && filtered.length === 0 ? (
        <EmptyState
          icon={Search}
          title="Ничего не найдено"
          description="Измените фильтры или поисковый запрос."
          actionLabel={hasFilters ? "Сбросить фильтры" : undefined}
          onAction={hasFilters ? onClearFilters : undefined}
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
                  <th className="px-4 py-3 font-medium">Приглашён / вступил</th>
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
                      <span className="block text-[11px] text-muted-foreground/80">
                        {row.kind === "invitation" ? "Приглашён" : "Вступил"}
                      </span>
                      {format(new Date(row.since), "d MMM yyyy", {
                        locale: dateFnsLocale(locale),
                      })}
                    </td>
                    <td className="px-4 py-3 text-right">
                      <StaffActionsMenu items={rowActions(row)} />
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
                  <StaffActionsMenu items={rowActions(row)} />
                </div>
                <div className="mt-3 flex flex-wrap items-center gap-2">
                  <StatusBadge>{roleLabel(row.role, locale)}</StatusBadge>
                  <StatusBadge tone={statusTone(row.status)}>
                    {statusLabel(row.status)}
                  </StatusBadge>
                  <span className="text-xs text-muted-foreground">
                    {row.kind === "invitation" ? "Приглашён" : "Вступил"}{" "}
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
  );
}
