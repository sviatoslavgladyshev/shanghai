"use client";

import { useMemo, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Plus, Search, Sparkles } from "lucide-react";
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
import {
  formatActiveStatus,
  formatCurrencyFromMinorUnits,
  formatDuration,
  majorToMinor,
  minorToMajorInput,
  pickLocalized,
} from "@/lib/format-business";
import { useLocale, useT } from "@/lib/i18n";
import { cn } from "@/lib/utils";

type StatusFilter = "all" | "active" | "inactive";

type Service = {
  id: string;
  name: unknown;
  description?: unknown;
  durationMinutes: number;
  priceMinor: number;
  currency: string;
  active: boolean;
  locationIds: string[];
  maximumParticipants?: number;
  bufferBeforeMinutes?: number;
  bufferAfterMinutes?: number;
};

type LocationOption = {
  id: string;
  name: string;
  active?: boolean;
};

const DURATION_PRESETS = [15, 30, 45, 60, 90, 120];

const emptyForm = {
  name: "",
  description: "",
  durationMinutes: 60,
  priceMajor: "",
  currency: "CNY",
  maximumParticipants: "1",
  bufferBeforeMinutes: "0",
  bufferAfterMinutes: "0",
  active: true,
  locationIds: [] as string[],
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

export function ServicesPanel({ enabled }: { enabled: boolean }) {
  const t = useT();
  const { locale } = useLocale();
  const business = useBusiness();
  const businessId = business.activeBusinessId;
  const canWrite = canWriteOps(business.permissions, business.role);
  const qc = useQueryClient();

  const [search, setSearch] = useState("");
  const [status, setStatus] = useState<StatusFilter>("all");
  const [dialogOpen, setDialogOpen] = useState(false);
  const [editing, setEditing] = useState<Service | null>(null);
  const [form, setForm] = useState(emptyForm);
  const [formError, setFormError] = useState("");
  const [archiveTarget, setArchiveTarget] = useState<Service | null>(null);

  const servicesQuery = useQuery({
    queryKey: ["business", businessId, "services"],
    queryFn: () =>
      apiFetch<Service[]>(
        `/business/services?businessId=${businessId}&includeInactive=true`,
      ),
    enabled: enabled && !!businessId,
  });

  const locationsQuery = useQuery({
    queryKey: ["business", businessId, "locations", "inventory"],
    queryFn: () =>
      apiFetch<LocationOption[]>(
        `/business/locations?businessId=${businessId}&includeInactive=true`,
      ),
    enabled: enabled && !!businessId,
  });

  const locationMap = useMemo(() => {
    const map = new Map<string, string>();
    for (const loc of locationsQuery.data ?? []) {
      map.set(loc.id, loc.name);
    }
    return map;
  }, [locationsQuery.data]);

  const activeLocations = useMemo(
    () => (locationsQuery.data ?? []).filter((loc) => loc.active !== false),
    [locationsQuery.data],
  );

  const items = servicesQuery.data ?? [];

  const filtered = useMemo(() => {
    const needle = search.trim().toLowerCase();
    return items.filter((service) => {
      if (status === "active" && !service.active) return false;
      if (status === "inactive" && service.active) return false;
      if (!needle) return true;
      const name = pickLocalized(service.name, "", locale).toLowerCase();
      const description = pickLocalized(service.description, "", locale).toLowerCase();
      return name.includes(needle) || description.includes(needle);
    });
  }, [items, search, status]);

  const save = useMutation({
    mutationFn: async () => {
      if (!businessId) throw new Error("Бизнес не выбран");
      if (!form.name.trim()) throw new Error("Укажите название");
      if (form.locationIds.length === 0) {
        throw new Error("Выберите хотя бы одну локацию");
      }
      const payload = {
        businessId,
        name: form.name.trim(),
        description: form.description.trim() || undefined,
        durationMinutes: Number(form.durationMinutes),
        priceMinor: majorToMinor(form.priceMajor),
        currency: form.currency || "CNY",
        maximumParticipants: Math.max(1, Number(form.maximumParticipants) || 1),
        bufferBeforeMinutes: Math.max(0, Number(form.bufferBeforeMinutes) || 0),
        bufferAfterMinutes: Math.max(0, Number(form.bufferAfterMinutes) || 0),
        active: form.active,
        locationIds: form.locationIds,
      };
      if (editing) {
        return apiFetch(`/business/services/${editing.id}`, {
          method: "PATCH",
          body: JSON.stringify(payload),
        });
      }
      return apiFetch("/business/services", {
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
        queryKey: ["business", businessId, "services"],
      });
    },
    onError: (error: Error) => setFormError(error.message),
  });

  const archive = useMutation({
    mutationFn: (service: Service) =>
      apiFetch(`/business/services/${service.id}/archive`, {
        method: "POST",
        body: JSON.stringify({ businessId }),
      }),
    onSuccess: async () => {
      setArchiveTarget(null);
      await qc.invalidateQueries({
        queryKey: ["business", businessId, "services"],
      });
    },
  });

  function openCreate() {
    setEditing(null);
    setForm({
      ...emptyForm,
      locationIds: activeLocations[0] ? [activeLocations[0].id] : [],
    });
    setFormError("");
    setDialogOpen(true);
  }

  function openEdit(service: Service) {
    setEditing(service);
    setForm({
      name: pickLocalized(service.name, "", locale),
      description: pickLocalized(service.description, "", locale),
      durationMinutes: service.durationMinutes || 60,
      priceMajor: minorToMajorInput(service.priceMinor),
      currency: service.currency || "CNY",
      maximumParticipants: String(service.maximumParticipants ?? 1),
      bufferBeforeMinutes: String(service.bufferBeforeMinutes ?? 0),
      bufferAfterMinutes: String(service.bufferAfterMinutes ?? 0),
      active: service.active,
      locationIds: service.locationIds ?? [],
    });
    setFormError("");
    setDialogOpen(true);
  }

  function toggleLocation(id: string) {
    setForm((prev) => ({
      ...prev,
      locationIds: prev.locationIds.includes(id)
        ? prev.locationIds.filter((item) => item !== id)
        : [...prev.locationIds, id],
    }));
  }

  const hasFilters = Boolean(search.trim() || status !== "all");

  return (
    <div className="space-y-5">
      <PageHeader
        title={t("pages.services.title")}
        description={t("pages.services.subtitle")}
        actions={
          canWrite ? (
            <Button
              type="button"
              className="h-10 w-auto rounded-xl px-4"
              onClick={openCreate}
            >
              <Plus className="h-4 w-4" aria-hidden />
              Создать услугу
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
                placeholder="Поиск по названию"
                className="h-11 rounded-xl pl-9"
                aria-label="Поиск услуг"
              />
            </div>
            <SegmentedControl
              value={status}
              onChange={setStatus}
              options={[
                { id: "all", label: "Все" },
                { id: "active", label: "Активные" },
                { id: "inactive", label: "Неактивные" },
              ]}
            />
          </div>
        </div>

        {servicesQuery.isLoading ? <TableSkeleton /> : null}

        {servicesQuery.isError ? (
          <div className="p-4">
            <ErrorState
              message={
                servicesQuery.error instanceof Error
                  ? servicesQuery.error.message
                  : "Не удалось загрузить услуги."
              }
              onRetry={() => void servicesQuery.refetch()}
            />
          </div>
        ) : null}

        {!servicesQuery.isLoading &&
        !servicesQuery.isError &&
        items.length === 0 ? (
          <EmptyState
            icon={Sparkles}
            title="Услуг пока нет"
            description="Добавьте первую услугу — гости смогут бронировать её в приложении."
            actionLabel={canWrite ? "Создать услугу" : undefined}
            onAction={canWrite ? openCreate : undefined}
          />
        ) : null}

        {!servicesQuery.isLoading &&
        !servicesQuery.isError &&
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

        {!servicesQuery.isLoading &&
        !servicesQuery.isError &&
        filtered.length > 0 ? (
          <>
            <div className="hidden overflow-x-auto md:block">
              <table className="w-full min-w-[720px] border-collapse text-left text-sm">
                <thead>
                  <tr className="border-b border-border text-xs uppercase tracking-wide text-muted-foreground">
                    <th className="px-4 py-3 font-medium">Услуга</th>
                    <th className="px-4 py-3 font-medium">Длительность</th>
                    <th className="px-4 py-3 font-medium">Цена</th>
                    <th className="px-4 py-3 font-medium">Локации</th>
                    <th className="px-4 py-3 font-medium">Статус</th>
                    <th className="px-4 py-3 font-medium">
                      <span className="sr-only">Действия</span>
                    </th>
                  </tr>
                </thead>
                <tbody>
                  {filtered.map((service) => (
                    <tr
                      key={service.id}
                      className="border-b border-border last:border-0 hover:bg-muted/40"
                    >
                      <td className="px-4 py-3">
                        <div className="font-medium text-foreground">
                          {pickLocalized(service.name, "", locale)}
                        </div>
                        {pickLocalized(service.description, "", locale) ? (
                          <div className="mt-0.5 line-clamp-1 text-xs text-muted-foreground">
                            {pickLocalized(service.description, "", locale)}
                          </div>
                        ) : null}
                      </td>
                      <td className="px-4 py-3 text-muted-foreground">
                        {formatDuration(service.durationMinutes)}
                      </td>
                      <td className="px-4 py-3 text-foreground">
                        {formatCurrencyFromMinorUnits(
                          service.priceMinor,
                          service.currency,
                        )}
                      </td>
                      <td className="px-4 py-3 text-muted-foreground">
                        {(service.locationIds ?? [])
                          .map((id) => locationMap.get(id) ?? "Локация")
                          .join(", ") || "—"}
                      </td>
                      <td className="px-4 py-3">
                        <StatusBadge
                          tone={service.active ? "success" : "neutral"}
                        >
                          {formatActiveStatus(service.active)}
                        </StatusBadge>
                      </td>
                      <td className="px-4 py-3">
                        <div className="flex flex-wrap gap-2">
                          {canWrite ? (
                            <>
                              <Button
                                type="button"
                                variant="outline"
                                size="sm"
                                className="h-9 w-auto"
                                onClick={() => openEdit(service)}
                              >
                                Изменить
                              </Button>
                              <Button
                                type="button"
                                variant="ghost"
                                size="sm"
                                className="h-9 w-auto text-destructive"
                                onClick={() => setArchiveTarget(service)}
                              >
                                Архив
                              </Button>
                            </>
                          ) : null}
                        </div>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>

            <div className="space-y-2 p-3 md:hidden">
              {filtered.map((service) => (
                <article
                  key={service.id}
                  className="rounded-xl border border-border p-4"
                >
                  <div className="flex items-start justify-between gap-3">
                    <div className="min-w-0">
                      <h2 className="m-0 text-base font-semibold">
                        {pickLocalized(service.name, "", locale)}
                      </h2>
                      <p className="mt-1 m-0 text-sm text-muted-foreground">
                        {formatDuration(service.durationMinutes)} ·{" "}
                        {formatCurrencyFromMinorUnits(
                          service.priceMinor,
                          service.currency,
                        )}
                      </p>
                    </div>
                    <StatusBadge tone={service.active ? "success" : "neutral"}>
                      {formatActiveStatus(service.active)}
                    </StatusBadge>
                  </div>
                  {canWrite ? (
                    <div className="mt-3 flex gap-2">
                      <Button
                        type="button"
                        variant="outline"
                        size="sm"
                        className="h-9 w-auto"
                        onClick={() => openEdit(service)}
                      >
                        Изменить
                      </Button>
                      <Button
                        type="button"
                        variant="ghost"
                        size="sm"
                        className="h-9 w-auto text-destructive"
                        onClick={() => setArchiveTarget(service)}
                      >
                        Архив
                      </Button>
                    </div>
                  ) : null}
                </article>
              ))}
            </div>

            <p className="m-0 border-t border-border px-4 py-3 text-xs text-muted-foreground">
              Показано {filtered.length} из {items.length}
            </p>
          </>
        ) : null}
      </Card>

      <FormDialog
        open={dialogOpen}
        onClose={() => {
          if (save.isPending) return;
          setDialogOpen(false);
        }}
        title={editing ? "Редактировать услугу" : "Новая услуга"}
        description="Укажите параметры услуги для бронирования."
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
            <Label htmlFor="service-name">Название</Label>
            <Input
              id="service-name"
              value={form.name}
              onChange={(event) =>
                setForm((prev) => ({ ...prev, name: event.target.value }))
              }
              placeholder="Например, Чайная церемония"
            />
          </div>
          <div className="space-y-2">
            <Label htmlFor="service-description">Описание</Label>
            <textarea
              id="service-description"
              className="auth-input min-h-[88px] w-full rounded-lg border border-border bg-background px-3 py-2 text-sm"
              value={form.description}
              onChange={(event) =>
                setForm((prev) => ({
                  ...prev,
                  description: event.target.value,
                }))
              }
              placeholder="Кратко опишите, что входит в услугу"
            />
          </div>
          <div className="space-y-2">
            <Label>Длительность</Label>
            <div className="flex flex-wrap gap-2">
              {DURATION_PRESETS.map((minutes) => (
                <button
                  key={minutes}
                  type="button"
                  className={cn(
                    "h-9 rounded-lg border px-3 text-sm transition-colors",
                    form.durationMinutes === minutes
                      ? "border-primary bg-primary/10 text-foreground"
                      : "border-border text-muted-foreground hover:text-foreground",
                  )}
                  onClick={() =>
                    setForm((prev) => ({ ...prev, durationMinutes: minutes }))
                  }
                >
                  {formatDuration(minutes)}
                </button>
              ))}
            </div>
          </div>
          <div className="grid gap-4 sm:grid-cols-2">
            <div className="space-y-2">
              <Label htmlFor="service-price">Цена</Label>
              <Input
                id="service-price"
                inputMode="decimal"
                value={form.priceMajor}
                onChange={(event) =>
                  setForm((prev) => ({
                    ...prev,
                    priceMajor: event.target.value,
                  }))
                }
                placeholder="168"
              />
            </div>
            <div className="space-y-2">
              <Label htmlFor="service-currency">Валюта</Label>
              <Input
                id="service-currency"
                value={form.currency}
                onChange={(event) =>
                  setForm((prev) => ({
                    ...prev,
                    currency: event.target.value.toUpperCase().slice(0, 3),
                  }))
                }
                placeholder="CNY"
              />
            </div>
            <div className="space-y-2">
              <Label htmlFor="service-max">Макс. участников</Label>
              <Input
                id="service-max"
                inputMode="numeric"
                value={form.maximumParticipants}
                onChange={(event) =>
                  setForm((prev) => ({
                    ...prev,
                    maximumParticipants: event.target.value,
                  }))
                }
              />
            </div>
            <div className="space-y-2">
              <Label className="flex items-center gap-2">
                <input
                  type="checkbox"
                  checked={form.active}
                  onChange={(event) =>
                    setForm((prev) => ({
                      ...prev,
                      active: event.target.checked,
                    }))
                  }
                />
                Активна
              </Label>
            </div>
          </div>
          <div className="grid gap-4 sm:grid-cols-2">
            <div className="space-y-2">
              <Label htmlFor="service-buffer-before">Буфер до (мин)</Label>
              <Input
                id="service-buffer-before"
                inputMode="numeric"
                value={form.bufferBeforeMinutes}
                onChange={(event) =>
                  setForm((prev) => ({
                    ...prev,
                    bufferBeforeMinutes: event.target.value,
                  }))
                }
              />
            </div>
            <div className="space-y-2">
              <Label htmlFor="service-buffer-after">Буфер после (мин)</Label>
              <Input
                id="service-buffer-after"
                inputMode="numeric"
                value={form.bufferAfterMinutes}
                onChange={(event) =>
                  setForm((prev) => ({
                    ...prev,
                    bufferAfterMinutes: event.target.value,
                  }))
                }
              />
            </div>
          </div>
          <div className="space-y-2">
            <Label>Локации</Label>
            {activeLocations.length === 0 ? (
              <p className="m-0 text-sm text-muted-foreground">
                Сначала добавьте локацию в разделе «Локации».
              </p>
            ) : (
              <div className="space-y-2 rounded-xl border border-border p-3">
                {activeLocations.map((location) => (
                  <label
                    key={location.id}
                    className="flex items-center gap-2 text-sm"
                  >
                    <input
                      type="checkbox"
                      checked={form.locationIds.includes(location.id)}
                      onChange={() => toggleLocation(location.id)}
                    />
                    {location.name}
                  </label>
                ))}
              </div>
            )}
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
          if (archiveTarget) archive.mutate(archiveTarget);
        }}
        title="Архивировать услугу?"
        description={
          archiveTarget
            ? `«${pickLocalized(archiveTarget.name, "", locale)}» станет недоступна для новых бронирований.`
            : ""
        }
        confirmLabel="Архивировать"
        destructive
        busy={archive.isPending}
      />
    </div>
  );
}
