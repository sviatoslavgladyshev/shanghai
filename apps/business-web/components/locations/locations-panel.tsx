"use client";

import { useEffect, useMemo, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { MapPin, Plus, Search } from "lucide-react";
import { AmapLocationPicker } from "@/components/locations/amap-location-picker";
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
import { canWriteOps } from "@/lib/permissions";
import {
  COMMON_TIMEZONES,
  formatActiveStatus,
  formatTimezone,
} from "@/lib/format-business";
import { guestCapacityLabel } from "@/lib/format-relative";
import { useLocale, useT } from "@/lib/i18n";
import { cn } from "@/lib/utils";

type StatusFilter = "all" | "active" | "inactive";

type Location = {
  id: string;
  name: string;
  address: string;
  timezone: string;
  capacity?: number | null;
  slotIntervalMinutes?: number;
  active: boolean;
  latitude?: number | null;
  longitude?: number | null;
  amapPlaceId?: string | null;
};

type ScheduleRow = {
  weekday: number;
  closed: boolean;
  opensAt: string;
  closesAt: string;
};

const WEEKDAY_ORDER = [1, 2, 3, 4, 5, 6, 0] as const;
const WEEKDAY_LABELS: Record<number, string> = {
  1: "Пн",
  2: "Вт",
  3: "Ср",
  4: "Чт",
  5: "Пт",
  6: "Сб",
  0: "Вс",
};

const emptyForm = {
  name: "",
  address: "",
  timezone: "Asia/Shanghai",
  capacity: "",
  slotIntervalMinutes: "30",
  active: true,
  latitude: null as number | null,
  longitude: null as number | null,
  amapPlaceId: null as string | null,
};

function defaultSchedule(): ScheduleRow[] {
  return WEEKDAY_ORDER.map((weekday) => ({
    weekday,
    closed: weekday === 0,
    opensAt: "10:00",
    closesAt: "22:00",
  }));
}


export function LocationsPanel({ enabled }: { enabled: boolean }) {
  const { locale } = useLocale();
  const t = useT();
  const business = useBusiness();
  const businessId = business.activeBusinessId;
  const canWrite = canWriteOps(business.permissions, business.role);
  const qc = useQueryClient();

  const [search, setSearch] = useState("");
  const [status, setStatus] = useState<StatusFilter>("all");
  const [dialogOpen, setDialogOpen] = useState(false);
  const [editing, setEditing] = useState<Location | null>(null);
  const [form, setForm] = useState(emptyForm);
  const [schedule, setSchedule] = useState<ScheduleRow[]>(defaultSchedule);
  const [formError, setFormError] = useState("");
  const [archiveTarget, setArchiveTarget] = useState<Location | null>(null);

  const locationsQuery = useQuery({
    queryKey: ["business", businessId, "locations", "inventory"],
    queryFn: () =>
      apiFetch<Location[]>(
        `/business/locations?businessId=${businessId}&includeInactive=true`,
      ),
    enabled: enabled && !!businessId,
  });

  const schedulesQuery = useQuery({
    queryKey: ["business", businessId, "location-schedules", editing?.id],
    queryFn: () =>
      apiFetch<Array<{ weekday: number; opensAt?: string; closesAt?: string }>>(
        `/business/locations/${editing!.id}/schedules?businessId=${businessId}`,
      ),
    enabled: enabled && !!businessId && !!editing?.id && dialogOpen,
  });

  useEffect(() => {
    if (!editing) {
      setSchedule(defaultSchedule());
      return;
    }
    if (!schedulesQuery.data) return;
    const byDay = new Map(
      schedulesQuery.data.map((row) => [row.weekday, row]),
    );
    setSchedule(
      WEEKDAY_ORDER.map((weekday) => {
        const row = byDay.get(weekday);
        if (!row?.opensAt || !row?.closesAt) {
          return {
            weekday,
            closed: true,
            opensAt: "10:00",
            closesAt: "22:00",
          };
        }
        return {
          weekday,
          closed: false,
          opensAt: String(row.opensAt).slice(0, 5),
          closesAt: String(row.closesAt).slice(0, 5),
        };
      }),
    );
  }, [editing, schedulesQuery.data]);

  const items = locationsQuery.data ?? [];

  const filtered = useMemo(() => {
    const needle = search.trim().toLowerCase();
    return items.filter((location) => {
      if (status === "active" && !location.active) return false;
      if (status === "inactive" && location.active) return false;
      if (!needle) return true;
      return (
        location.name.toLowerCase().includes(needle) ||
        (location.address ?? "").toLowerCase().includes(needle)
      );
    });
  }, [items, search, status]);

  const save = useMutation({
    mutationFn: async () => {
      if (!businessId) throw new Error("Бизнес не выбран");
      if (!form.name.trim()) throw new Error("Укажите название");
      if (!form.address.trim()) throw new Error("Укажите адрес");
      const payload = {
        businessId,
        name: form.name.trim(),
        address: form.address.trim(),
        timezone: form.timezone || "Asia/Shanghai",
        capacity: form.capacity.trim()
          ? Math.max(1, Number(form.capacity) || 1)
          : undefined,
        slotIntervalMinutes: Math.max(
          5,
          Number(form.slotIntervalMinutes) || 30,
        ),
        active: form.active,
        latitude: form.latitude,
        longitude: form.longitude,
        amapPlaceId: form.amapPlaceId,
      };
      let locationId = editing?.id;
      if (editing) {
        await apiFetch(`/business/locations/${editing.id}`, {
          method: "PATCH",
          body: JSON.stringify(payload),
        });
      } else {
        const created = await apiFetch<Location>("/business/locations", {
          method: "POST",
          body: JSON.stringify(payload),
        });
        locationId = created.id;
      }
      if (locationId) {
        await apiFetch(`/business/locations/${locationId}/schedules`, {
          method: "PUT",
          body: JSON.stringify({
            businessId,
            days: schedule.map((day) =>
              day.closed
                ? { weekday: day.weekday, closed: true }
                : {
                    weekday: day.weekday,
                    closed: false,
                    opensAt: day.opensAt,
                    closesAt: day.closesAt,
                  },
            ),
          }),
        });
      }
    },
    onSuccess: async () => {
      setDialogOpen(false);
      setEditing(null);
      setForm(emptyForm);
      setSchedule(defaultSchedule());
      setFormError("");
      await Promise.all([
        qc.invalidateQueries({
          queryKey: ["business", businessId, "locations"],
        }),
        qc.invalidateQueries({
          queryKey: ["business", businessId, "location-schedules"],
        }),
      ]);
    },
    onError: (error: Error) => setFormError(error.message),
  });

  const archive = useMutation({
    mutationFn: (location: Location) =>
      apiFetch(`/business/locations/${location.id}/archive`, {
        method: "POST",
        body: JSON.stringify({ businessId }),
      }),
    onSuccess: async () => {
      setArchiveTarget(null);
      await qc.invalidateQueries({
        queryKey: ["business", businessId, "locations"],
      });
    },
  });

  function openCreate() {
    setEditing(null);
    setForm(emptyForm);
    setSchedule(defaultSchedule());
    setFormError("");
    setDialogOpen(true);
  }

  function openEdit(location: Location) {
    setEditing(location);
    setForm({
      name: location.name,
      address: location.address ?? "",
      timezone: location.timezone || "Asia/Shanghai",
      capacity:
        location.capacity != null ? String(location.capacity) : "",
      slotIntervalMinutes: String(location.slotIntervalMinutes ?? 30),
      active: location.active,
      latitude: location.latitude ?? null,
      longitude: location.longitude ?? null,
      amapPlaceId: location.amapPlaceId ?? null,
    });
    setFormError("");
    setDialogOpen(true);
  }

  function updateSchedule(weekday: number, patch: Partial<ScheduleRow>) {
    setSchedule((prev) =>
      prev.map((row) =>
        row.weekday === weekday ? { ...row, ...patch } : row,
      ),
    );
  }

  const hasFilters = Boolean(search.trim() || status !== "all");

  return (
    <div className="space-y-5">
      <PageHeader
        title={t("pages.locations.title")}
        description={t("pages.locations.subtitle")}
        actions={
          canWrite ? (
            <Button
              type="button"
              className="h-10 w-auto rounded-xl px-4"
              onClick={openCreate}
            >
              <Plus className="h-4 w-4" aria-hidden />
              Добавить локацию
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
                placeholder="Поиск по названию или адресу"
                className="h-11 rounded-xl pl-9"
                aria-label="Поиск локаций"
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

        {locationsQuery.isLoading ? <TableSkeleton /> : null}

        {locationsQuery.isError ? (
          <div className="p-4">
            <ErrorState
              message={
                locationsQuery.error instanceof Error
                  ? locationsQuery.error.message
                  : "Не удалось загрузить локации."
              }
              onRetry={() => void locationsQuery.refetch()}
            />
          </div>
        ) : null}

        {!locationsQuery.isLoading &&
        !locationsQuery.isError &&
        items.length === 0 ? (
          <EmptyState
            icon={MapPin}
            title="Локаций пока нет"
            description="Добавьте площадку, чтобы привязать услуги и расписание."
            actionLabel={canWrite ? "Добавить локацию" : undefined}
            onAction={canWrite ? openCreate : undefined}
          />
        ) : null}

        {!locationsQuery.isLoading &&
        !locationsQuery.isError &&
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

        {!locationsQuery.isLoading &&
        !locationsQuery.isError &&
        filtered.length > 0 ? (
          <div className="grid gap-3 p-3 sm:grid-cols-2 sm:p-4">
            {filtered.map((location) => (
              <article
                key={location.id}
                className="rounded-xl border border-border bg-card p-4 shadow-sm"
              >
                <div className="flex items-start justify-between gap-3">
                  <div className="min-w-0">
                    <h2 className="m-0 truncate text-base font-semibold text-foreground">
                      {location.name}
                    </h2>
                    <p className="mt-1 flex items-start gap-1.5 text-sm text-muted-foreground">
                      <MapPin
                        className="mt-0.5 h-3.5 w-3.5 shrink-0"
                        aria-hidden
                      />
                      <span>{location.address || "Адрес не указан"}</span>
                    </p>
                    {location.latitude != null && location.longitude != null ? (
                      <a
                        href={`https://uri.amap.com/marker?position=${location.longitude},${location.latitude}&name=${encodeURIComponent(location.name)}`}
                        target="_blank"
                        rel="noreferrer"
                        className="mt-1 inline-flex text-xs font-medium text-foreground underline-offset-2 hover:underline"
                      >
                        Открыть на карте
                      </a>
                    ) : null}
                  </div>
                  <StatusBadge tone={location.active ? "success" : "neutral"}>
                    {formatActiveStatus(location.active)}
                  </StatusBadge>
                </div>
                <dl className="mt-4 grid gap-2 text-sm sm:grid-cols-2">
                  <div>
                    <dt className="text-muted-foreground">Вместимость</dt>
                    <dd className="m-0 mt-0.5 font-medium text-foreground">
                      {typeof location.capacity === "number"
                        ? guestCapacityLabel(location.capacity, locale)
                        : "Не указана"}
                    </dd>
                  </div>
                  <div>
                    <dt className="text-muted-foreground">Часовой пояс</dt>
                    <dd className="m-0 mt-0.5 font-medium text-foreground">
                      {formatTimezone(location.timezone)}
                    </dd>
                  </div>
                  <div>
                    <dt className="text-muted-foreground">Интервал слотов</dt>
                    <dd className="m-0 mt-0.5 font-medium text-foreground">
                      {location.slotIntervalMinutes
                        ? `${location.slotIntervalMinutes} мин`
                        : "—"}
                    </dd>
                  </div>
                </dl>
                {canWrite ? (
                  <div className="mt-4 flex flex-wrap gap-2">
                    <Button
                      type="button"
                      variant="outline"
                      size="sm"
                      className="h-9 w-auto"
                      onClick={() => openEdit(location)}
                    >
                      Изменить
                    </Button>
                    <Button
                      type="button"
                      variant="ghost"
                      size="sm"
                      className="h-9 w-auto text-destructive"
                      onClick={() => setArchiveTarget(location)}
                    >
                      Архив
                    </Button>
                  </div>
                ) : null}
              </article>
            ))}
          </div>
        ) : null}
      </Card>

      <FormDialog
        open={dialogOpen}
        onClose={() => {
          if (save.isPending) return;
          setDialogOpen(false);
        }}
        title={editing ? "Редактировать локацию" : "Новая локация"}
        description="Найдите адрес, отметьте точку на карте и задайте расписание."
        size="xl"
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
          <div className="grid gap-4 sm:grid-cols-2">
            <div className="space-y-2 sm:col-span-2">
              <Label htmlFor="location-name">Название</Label>
              <Input
                id="location-name"
                value={form.name}
                onChange={(event) =>
                  setForm((prev) => ({ ...prev, name: event.target.value }))
                }
                placeholder="Главный зал"
              />
            </div>
            <div className="sm:col-span-2">
              <AmapLocationPicker
                businessId={businessId}
                cityHint="上海"
                disabled={save.isPending}
                value={{
                  address: form.address,
                  latitude: form.latitude,
                  longitude: form.longitude,
                  amapPlaceId: form.amapPlaceId,
                }}
                onChange={(next) => {
                  setForm((prev) => ({
                    ...prev,
                    name: prev.name.trim() ? prev.name : next.name ?? prev.name,
                    address: next.address,
                    latitude: next.latitude,
                    longitude: next.longitude,
                    amapPlaceId: next.amapPlaceId,
                  }));
                }}
              />
            </div>
            <div className="space-y-2 sm:col-span-2">
              <Label htmlFor="location-address">Адрес</Label>
              <Input
                id="location-address"
                value={form.address}
                onChange={(event) =>
                  setForm((prev) => ({ ...prev, address: event.target.value }))
                }
                placeholder="Улица, номер дома"
              />
            </div>
            <div className="space-y-2">
              <Label htmlFor="location-timezone">Часовой пояс</Label>
              <select
                id="location-timezone"
                className="auth-input h-11 w-full rounded-lg border border-border bg-background px-3 text-sm"
                value={form.timezone}
                onChange={(event) =>
                  setForm((prev) => ({
                    ...prev,
                    timezone: event.target.value,
                  }))
                }
              >
                {COMMON_TIMEZONES.map((tz) => (
                  <option key={tz.value} value={tz.value}>
                    {tz.label}
                  </option>
                ))}
              </select>
            </div>
            <div className="space-y-2">
              <Label htmlFor="location-capacity">Вместимость</Label>
              <Input
                id="location-capacity"
                inputMode="numeric"
                value={form.capacity}
                onChange={(event) =>
                  setForm((prev) => ({
                    ...prev,
                    capacity: event.target.value,
                  }))
                }
                placeholder="40"
              />
            </div>
            <div className="space-y-2">
              <Label htmlFor="location-slot">Интервал слотов (мин)</Label>
              <Input
                id="location-slot"
                inputMode="numeric"
                value={form.slotIntervalMinutes}
                onChange={(event) =>
                  setForm((prev) => ({
                    ...prev,
                    slotIntervalMinutes: event.target.value,
                  }))
                }
              />
            </div>
            <div className="flex items-end">
              <Label className="flex items-center gap-2 pb-3">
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

          <div className="space-y-2">
            <Label>Расписание</Label>
            <div className="space-y-2 rounded-xl border border-border p-3">
              {schedule.map((day) => (
                <div
                  key={day.weekday}
                  className={cn(
                    "grid grid-cols-[3rem_auto_1fr_1fr] items-center gap-2",
                    day.closed && "opacity-60",
                  )}
                >
                  <span className="text-sm font-medium">
                    {WEEKDAY_LABELS[day.weekday]}
                  </span>
                  <label className="flex items-center gap-1.5 text-xs text-muted-foreground">
                    <input
                      type="checkbox"
                      checked={day.closed}
                      onChange={(event) =>
                        updateSchedule(day.weekday, {
                          closed: event.target.checked,
                        })
                      }
                    />
                    Выходной
                  </label>
                  <Input
                    type="time"
                    value={day.opensAt}
                    disabled={day.closed}
                    onChange={(event) =>
                      updateSchedule(day.weekday, {
                        opensAt: event.target.value,
                      })
                    }
                    aria-label={`${WEEKDAY_LABELS[day.weekday]} открытие`}
                  />
                  <Input
                    type="time"
                    value={day.closesAt}
                    disabled={day.closed}
                    onChange={(event) =>
                      updateSchedule(day.weekday, {
                        closesAt: event.target.value,
                      })
                    }
                    aria-label={`${WEEKDAY_LABELS[day.weekday]} закрытие`}
                  />
                </div>
              ))}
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
          if (archiveTarget) archive.mutate(archiveTarget);
        }}
        title="Архивировать локацию?"
        description={
          archiveTarget
            ? `«${archiveTarget.name}» больше не будет доступна для бронирований.`
            : ""
        }
        confirmLabel="Архивировать"
        destructive
        busy={archive.isPending}
      />
    </div>
  );
}
