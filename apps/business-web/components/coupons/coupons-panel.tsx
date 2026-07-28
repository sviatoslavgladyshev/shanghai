"use client";

import { useMemo, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Plus, Search, Ticket } from "lucide-react";
import { PageHeader } from "@/components/shared/page-header";
import {
  EmptyState,
  ErrorState,
  SegmentedControl,
  StatusBadge,
  TableSkeleton,
} from "@/components/shared/empty-state";
import { ConfirmActionDialog, FormDialog } from "@/components/shared/form-dialog";
import { Button, Card, Input, Label } from "@/components/ui";
import { apiFetch } from "@/lib/api";
import { useBusiness } from "@/lib/business-context";
import { useLocale, useT } from "@/lib/i18n";
import {
  couponBenefitLabel,
  couponStatusTone,
  formatCouponStatus,
  formatCouponType,
  formatDateRange,
  majorToMinor,
  minorToMajorInput,
  pickLocalized,
} from "@/lib/format-business";

type StatusFilter =
  | "all"
  | "ACTIVE"
  | "DRAFT"
  | "SCHEDULED"
  | "PAUSED"
  | "EXPIRED"
  | "DISABLED";

type CouponType = "PERCENTAGE_DISCOUNT" | "FIXED_AMOUNT_DISCOUNT";

type CouponRow = {
  id: string;
  title: Record<string, string> | string;
  status: string;
  type: string;
  starts_at?: string;
  expires_at?: string;
  startsAt?: string;
  expiresAt?: string;
  discount_percentage?: number | string | null;
  discountPercentage?: number | string | null;
  discount_minor?: number | null;
  discountMinor?: number | null;
  currency?: string | null;
  code?: string | null;
  total_redemption_limit?: number | null;
  totalRedemptionLimit?: number | null;
};

const emptyForm = {
  title: "",
  type: "PERCENTAGE_DISCOUNT" as CouponType,
  discountPercentage: "20",
  discountMajor: "",
  currency: "CNY",
  startsAt: "",
  expiresAt: "",
  code: "",
  totalRedemptionLimit: "",
};

function canWriteOps(permissions: string[], role?: string) {
  return (
    permissions.includes("*") ||
    permissions.includes("operations.write") ||
    role === "owner" ||
    role === "admin" ||
    role === "manager"
  );
}

function toLocalInput(iso?: string | null) {
  if (!iso) return "";
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return "";
  const pad = (n: number) => String(n).padStart(2, "0");
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}T${pad(date.getHours())}:${pad(date.getMinutes())}`;
}

function fromLocalInput(value: string) {
  if (!value) return "";
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return "";
  return date.toISOString();
}

function couponStarts(coupon: CouponRow) {
  return coupon.starts_at ?? coupon.startsAt ?? null;
}

function couponExpires(coupon: CouponRow) {
  return coupon.expires_at ?? coupon.expiresAt ?? null;
}

export function CouponsPanel({ enabled }: { enabled: boolean }) {
  const t = useT();
  const { locale } = useLocale();
  const business = useBusiness();
  const businessId = business.activeBusinessId;
  const canWrite = canWriteOps(business.permissions, business.role);
  const qc = useQueryClient();

  const [search, setSearch] = useState("");
  const [status, setStatus] = useState<StatusFilter>("all");
  const [dialogOpen, setDialogOpen] = useState(false);
  const [editing, setEditing] = useState<CouponRow | null>(null);
  const [form, setForm] = useState(emptyForm);
  const [formError, setFormError] = useState("");
  const [archiveTarget, setArchiveTarget] = useState<CouponRow | null>(null);

  const query = useQuery({
    queryKey: ["business", businessId, "coupons"],
    queryFn: () =>
      apiFetch<CouponRow[]>(`/business/coupons?businessId=${businessId}`),
    enabled: enabled && !!businessId,
  });

  const items = query.data ?? [];

  const filtered = useMemo(() => {
    const needle = search.trim().toLowerCase();
    return items.filter((coupon) => {
      const current = (coupon.status ?? "").toUpperCase();
      if (status !== "all" && current !== status) return false;
      if (!needle) return true;
      const title = pickLocalized(coupon.title, "", locale).toLowerCase();
      const code = (coupon.code ?? "").toLowerCase();
      return title.includes(needle) || code.includes(needle);
    });
  }, [items, search, status]);

  const save = useMutation({
    mutationFn: async () => {
      if (!businessId) throw new Error("Бизнес не выбран");
      if (!form.title.trim()) throw new Error("Укажите название");
      if (!form.startsAt || !form.expiresAt) {
        throw new Error("Укажите даты начала и окончания");
      }
      const startsAt = fromLocalInput(form.startsAt);
      const expiresAt = fromLocalInput(form.expiresAt);
      if (!startsAt || !expiresAt) throw new Error("Некорректные даты");
      const payload: Record<string, unknown> = {
        businessId,
        title: { ru: form.title.trim() },
        type: form.type,
        startsAt,
        expiresAt,
        currency: form.currency || "CNY",
      };
      if (form.code.trim()) payload.code = form.code.trim();
      if (form.totalRedemptionLimit.trim()) {
        payload.totalRedemptionLimit = Math.max(
          1,
          Number(form.totalRedemptionLimit) || 1,
        );
      }
      if (form.type === "PERCENTAGE_DISCOUNT") {
        payload.discountPercentage = Math.min(
          100,
          Math.max(0, Number(form.discountPercentage) || 0),
        );
      } else {
        payload.discountMinor = majorToMinor(form.discountMajor);
      }
      if (editing) {
        return apiFetch(`/business/coupons/${editing.id}`, {
          method: "PATCH",
          body: JSON.stringify(payload),
        });
      }
      return apiFetch("/business/coupons", {
        method: "POST",
        body: JSON.stringify(payload),
      });
    },
    onSuccess: async () => {
      setDialogOpen(false);
      setEditing(null);
      setForm(emptyForm);
      setFormError("");
      await qc.invalidateQueries({
        queryKey: ["business", businessId, "coupons"],
      });
    },
    onError: (error: Error) => setFormError(error.message),
  });

  const action = useMutation({
    mutationFn: ({
      id,
      actionName,
    }: {
      id: string;
      actionName: "activate" | "pause" | "archive";
    }) =>
      apiFetch(`/business/coupons/${id}/${actionName}`, {
        method: "POST",
        body:
          actionName === "archive"
            ? JSON.stringify({ businessId })
            : undefined,
      }),
    onSuccess: async () => {
      setArchiveTarget(null);
      await qc.invalidateQueries({
        queryKey: ["business", businessId, "coupons"],
      });
    },
  });

  function openCreate() {
    const now = new Date();
    const later = new Date(now.getTime() + 30 * 24 * 60 * 60 * 1000);
    setEditing(null);
    setForm({
      ...emptyForm,
      startsAt: toLocalInput(now.toISOString()),
      expiresAt: toLocalInput(later.toISOString()),
    });
    setFormError("");
    setDialogOpen(true);
  }

  function openEdit(coupon: CouponRow) {
    const type =
      (coupon.type ?? "").toUpperCase() === "FIXED_AMOUNT_DISCOUNT"
        ? "FIXED_AMOUNT_DISCOUNT"
        : "PERCENTAGE_DISCOUNT";
    setEditing(coupon);
    setForm({
      title: pickLocalized(coupon.title, "", locale),
      type,
      discountPercentage: String(
        coupon.discount_percentage ?? coupon.discountPercentage ?? 10,
      ),
      discountMajor: minorToMajorInput(
        coupon.discount_minor ?? coupon.discountMinor,
      ),
      currency: coupon.currency || "CNY",
      startsAt: toLocalInput(couponStarts(coupon)),
      expiresAt: toLocalInput(couponExpires(coupon)),
      code: coupon.code ?? "",
      totalRedemptionLimit: String(
        coupon.total_redemption_limit ??
          coupon.totalRedemptionLimit ??
          "",
      ),
    });
    setFormError("");
    setDialogOpen(true);
  }

  const hasFilters = Boolean(search.trim() || status !== "all");

  return (
    <div className="space-y-5">
      <PageHeader
        title={t("pages.coupons.title")}
        description={t("pages.coupons.subtitle")}
        actions={
          canWrite ? (
            <Button
              type="button"
              className="h-10 w-auto rounded-xl px-4"
              onClick={openCreate}
            >
              <Plus className="h-4 w-4" aria-hidden />
              Создать купон
            </Button>
          ) : null
        }
      />

      <Card className="overflow-hidden rounded-2xl border-border shadow-sm">
        <div className="space-y-3 border-b border-border p-3 sm:p-4">
          <div className="flex flex-col gap-3 lg:flex-row lg:items-center lg:justify-between">
            <div className="relative w-full lg:max-w-[340px]">
              <Search
                className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground"
                aria-hidden
              />
              <Input
                value={search}
                onChange={(event) => setSearch(event.target.value)}
                placeholder="Поиск по названию или коду"
                className="h-11 rounded-xl pl-9"
                aria-label="Поиск купонов"
              />
            </div>
            <SegmentedControl
              value={status}
              onChange={setStatus}
              className="w-full overflow-x-auto sm:w-auto"
              options={[
                { id: "all", label: "Все" },
                { id: "ACTIVE", label: "Активные" },
                { id: "PAUSED", label: "Пауза" },
                { id: "DRAFT", label: "Черновики" },
                { id: "EXPIRED", label: "Истекшие" },
              ]}
            />
          </div>
        </div>

        {query.isLoading ? <TableSkeleton /> : null}

        {query.isError ? (
          <div className="p-4">
            <ErrorState
              message={
                query.error instanceof Error
                  ? query.error.message
                  : "Не удалось загрузить купоны."
              }
              onRetry={() => void query.refetch()}
            />
          </div>
        ) : null}

        {!query.isLoading && !query.isError && items.length === 0 ? (
          <EmptyState
            icon={Ticket}
            title="Купонов пока нет"
            description="Создайте предложение, чтобы привлечь гостей."
            actionLabel={canWrite ? "Создать купон" : undefined}
            onAction={canWrite ? openCreate : undefined}
          />
        ) : null}

        {!query.isLoading &&
        !query.isError &&
        items.length > 0 &&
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
                    setStatus("all");
                  }
                : undefined
            }
          />
        ) : null}

        {!query.isLoading && !query.isError && filtered.length > 0 ? (
          <>
            <div className="hidden overflow-x-auto md:block">
              <table className="w-full min-w-[760px] border-collapse text-left text-sm">
                <thead>
                  <tr className="border-b border-border text-xs uppercase tracking-wide text-muted-foreground">
                    <th className="px-4 py-3 font-medium">Купон</th>
                    <th className="px-4 py-3 font-medium">Тип</th>
                    <th className="px-4 py-3 font-medium">Выгода</th>
                    <th className="px-4 py-3 font-medium">Период</th>
                    <th className="px-4 py-3 font-medium">Статус</th>
                    <th className="px-4 py-3 font-medium">
                      <span className="sr-only">Действия</span>
                    </th>
                  </tr>
                </thead>
                <tbody>
                  {filtered.map((coupon) => {
                    const current = (coupon.status ?? "").toUpperCase();
                    return (
                      <tr
                        key={coupon.id}
                        className="border-b border-border last:border-0 hover:bg-muted/40"
                      >
                        <td className="px-4 py-3">
                          <div className="font-medium text-foreground">
                            {pickLocalized(coupon.title, "", locale)}
                          </div>
                          {coupon.code ? (
                            <div className="mt-0.5 text-xs text-muted-foreground">
                              Код: {coupon.code}
                            </div>
                          ) : null}
                        </td>
                        <td className="px-4 py-3 text-muted-foreground">
                          {formatCouponType(coupon.type)}
                        </td>
                        <td className="px-4 py-3 text-foreground">
                          {couponBenefitLabel(coupon)}
                        </td>
                        <td className="px-4 py-3 text-muted-foreground">
                          {formatDateRange(
                            couponStarts(coupon),
                            couponExpires(coupon),
                          )}
                        </td>
                        <td className="px-4 py-3">
                          <StatusBadge tone={couponStatusTone(coupon.status)}>
                            {formatCouponStatus(coupon.status)}
                          </StatusBadge>
                        </td>
                        <td className="px-4 py-3">
                          {canWrite ? (
                            <div className="flex flex-wrap gap-2">
                              <Button
                                type="button"
                                variant="outline"
                                size="sm"
                                className="h-9 w-auto"
                                onClick={() => openEdit(coupon)}
                              >
                                Изменить
                              </Button>
                              {current !== "ACTIVE" ? (
                                <Button
                                  type="button"
                                  variant="outline"
                                  size="sm"
                                  className="h-9 w-auto"
                                  disabled={action.isPending}
                                  onClick={() =>
                                    action.mutate({
                                      id: coupon.id,
                                      actionName: "activate",
                                    })
                                  }
                                >
                                  Запустить
                                </Button>
                              ) : (
                                <Button
                                  type="button"
                                  variant="outline"
                                  size="sm"
                                  className="h-9 w-auto"
                                  disabled={action.isPending}
                                  onClick={() =>
                                    action.mutate({
                                      id: coupon.id,
                                      actionName: "pause",
                                    })
                                  }
                                >
                                  Пауза
                                </Button>
                              )}
                              <Button
                                type="button"
                                variant="ghost"
                                size="sm"
                                className="h-9 w-auto text-destructive"
                                onClick={() => setArchiveTarget(coupon)}
                              >
                                Архив
                              </Button>
                            </div>
                          ) : null}
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>

            <div className="space-y-2 p-3 md:hidden">
              {filtered.map((coupon) => {
                const current = (coupon.status ?? "").toUpperCase();
                return (
                  <article
                    key={coupon.id}
                    className="rounded-xl border border-border p-4"
                  >
                    <div className="flex items-start justify-between gap-3">
                      <div>
                        <h2 className="m-0 text-base font-semibold">
                          {pickLocalized(coupon.title, "", locale)}
                        </h2>
                        <p className="mt-1 m-0 text-sm text-muted-foreground">
                          {formatCouponType(coupon.type)} ·{" "}
                          {couponBenefitLabel(coupon)}
                        </p>
                      </div>
                      <StatusBadge tone={couponStatusTone(coupon.status)}>
                        {formatCouponStatus(coupon.status)}
                      </StatusBadge>
                    </div>
                    <p className="mt-2 m-0 text-xs text-muted-foreground">
                      {formatDateRange(
                        couponStarts(coupon),
                        couponExpires(coupon),
                      )}
                    </p>
                    {canWrite ? (
                      <div className="mt-3 flex flex-wrap gap-2">
                        <Button
                          type="button"
                          variant="outline"
                          size="sm"
                          className="h-9 w-auto"
                          onClick={() => openEdit(coupon)}
                        >
                          Изменить
                        </Button>
                        {current !== "ACTIVE" ? (
                          <Button
                            type="button"
                            variant="outline"
                            size="sm"
                            className="h-9 w-auto"
                            onClick={() =>
                              action.mutate({
                                id: coupon.id,
                                actionName: "activate",
                              })
                            }
                          >
                            Запустить
                          </Button>
                        ) : (
                          <Button
                            type="button"
                            variant="outline"
                            size="sm"
                            className="h-9 w-auto"
                            onClick={() =>
                              action.mutate({
                                id: coupon.id,
                                actionName: "pause",
                              })
                            }
                          >
                            Пауза
                          </Button>
                        )}
                      </div>
                    ) : null}
                  </article>
                );
              })}
            </div>
          </>
        ) : null}
      </Card>

      <FormDialog
        open={dialogOpen}
        onClose={() => {
          if (save.isPending) return;
          setDialogOpen(false);
        }}
        title={editing ? "Редактировать купон" : "Новый купон"}
        description="Название, тип скидки и период действия."
        size="lg"
        footer={
          <>
            <Button
              type="button"
              variant="outline"
              className="h-10 w-auto"
              onClick={() => setDialogOpen(false)}
              disabled={save.isPending}
            >
              Отмена
            </Button>
            <Button
              type="button"
              className="h-10 w-auto"
              onClick={() => {
                setFormError("");
                save.mutate();
              }}
              disabled={save.isPending}
            >
              {save.isPending ? "Сохраняем…" : "Сохранить"}
            </Button>
          </>
        }
      >
        <div className="space-y-4">
          <div className="space-y-2">
            <Label htmlFor="coupon-title">Название</Label>
            <Input
              id="coupon-title"
              value={form.title}
              onChange={(event) =>
                setForm((prev) => ({ ...prev, title: event.target.value }))
              }
              placeholder="−20% на чайную церемонию"
            />
          </div>
          <div className="grid gap-4 sm:grid-cols-2">
            <div className="space-y-2">
              <Label htmlFor="coupon-type">Тип</Label>
              <select
                id="coupon-type"
                className="auth-input h-11 w-full rounded-lg border border-border bg-background px-3 text-sm"
                value={form.type}
                onChange={(event) =>
                  setForm((prev) => ({
                    ...prev,
                    type: event.target.value as CouponType,
                  }))
                }
              >
                <option value="PERCENTAGE_DISCOUNT">Процентная скидка</option>
                <option value="FIXED_AMOUNT_DISCOUNT">Фиксированная скидка</option>
              </select>
            </div>
            {form.type === "PERCENTAGE_DISCOUNT" ? (
              <div className="space-y-2">
                <Label htmlFor="coupon-pct">Скидка %</Label>
                <Input
                  id="coupon-pct"
                  inputMode="decimal"
                  value={form.discountPercentage}
                  onChange={(event) =>
                    setForm((prev) => ({
                      ...prev,
                      discountPercentage: event.target.value,
                    }))
                  }
                />
              </div>
            ) : (
              <div className="space-y-2">
                <Label htmlFor="coupon-amount">Скидка</Label>
                <Input
                  id="coupon-amount"
                  inputMode="decimal"
                  value={form.discountMajor}
                  onChange={(event) =>
                    setForm((prev) => ({
                      ...prev,
                      discountMajor: event.target.value,
                    }))
                  }
                  placeholder="50"
                />
              </div>
            )}
            <div className="space-y-2">
              <Label htmlFor="coupon-starts">Начало</Label>
              <Input
                id="coupon-starts"
                type="datetime-local"
                value={form.startsAt}
                onChange={(event) =>
                  setForm((prev) => ({
                    ...prev,
                    startsAt: event.target.value,
                  }))
                }
              />
            </div>
            <div className="space-y-2">
              <Label htmlFor="coupon-expires">Окончание</Label>
              <Input
                id="coupon-expires"
                type="datetime-local"
                value={form.expiresAt}
                onChange={(event) =>
                  setForm((prev) => ({
                    ...prev,
                    expiresAt: event.target.value,
                  }))
                }
              />
            </div>
            <div className="space-y-2">
              <Label htmlFor="coupon-code">Код (необязательно)</Label>
              <Input
                id="coupon-code"
                value={form.code}
                onChange={(event) =>
                  setForm((prev) => ({ ...prev, code: event.target.value }))
                }
                placeholder="TEA20"
              />
            </div>
            <div className="space-y-2">
              <Label htmlFor="coupon-limit">Лимит погашений</Label>
              <Input
                id="coupon-limit"
                inputMode="numeric"
                value={form.totalRedemptionLimit}
                onChange={(event) =>
                  setForm((prev) => ({
                    ...prev,
                    totalRedemptionLimit: event.target.value,
                  }))
                }
                placeholder="100"
              />
            </div>
          </div>
          {formError ? (
            <p className="m-0 text-sm text-destructive">{formError}</p>
          ) : null}
        </div>
      </FormDialog>

      <ConfirmActionDialog
        open={Boolean(archiveTarget)}
        onClose={() => setArchiveTarget(null)}
        onConfirm={() => {
          if (archiveTarget) {
            action.mutate({
              id: archiveTarget.id,
              actionName: "archive",
            });
          }
        }}
        title="Архивировать купон?"
        description={
          archiveTarget
            ? `«${pickLocalized(archiveTarget.title, "", locale)}» будет отключён.`
            : ""
        }
        confirmLabel="Архивировать"
        destructive
        busy={action.isPending}
      />
    </div>
  );
}
