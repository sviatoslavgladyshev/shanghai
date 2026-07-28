"use client";

import { useMemo, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { BookOpen, Plus, Trash2 } from "lucide-react";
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
  formatCatalogKind,
  formatCatalogStatus,
  formatCurrencyFromMinorUnits,
  majorToMinor,
  pickLocalized,
} from "@/lib/format-business";

type CatalogKind =
  | "MENU"
  | "PRODUCTS"
  | "TREATMENTS"
  | "SERVICES_LIST"
  | "CUSTOM";

type Localized = Record<string, string>;

type CatalogItem = {
  id: string;
  title: Localized;
  description?: Localized;
  price_minor?: number | null;
  priceMinor?: number | null;
  currency?: string;
  is_available?: boolean;
};

type CatalogSection = {
  id: string;
  title: Localized;
  items: CatalogItem[];
};

type Catalog = {
  id: string;
  business_id?: string;
  businessId?: string;
  kind: CatalogKind;
  title: Localized;
  description?: Localized;
  status: "DRAFT" | "PUBLISHED" | "ARCHIVED";
  photos?: Array<{ id: string; url: string }>;
  sections: CatalogSection[];
};

type Capabilities = {
  aiEnabled: boolean;
  modes: string[];
  kinds: CatalogKind[];
};

type Mode = "manual" | "ai_photo" | "photos_only";

function canWriteOps(permissions: string[], role?: string) {
  return (
    permissions.includes("*") ||
    permissions.includes("operations.write") ||
    role === "owner" ||
    role === "admin" ||
    role === "manager"
  );
}

function itemPrice(item: CatalogItem) {
  return item.price_minor ?? item.priceMinor ?? null;
}

async function uploadCatalogPhoto(catalogId: string, file: File) {
  const prep = await apiFetch<{ key: string; url: string }>("/uploads", {
    method: "POST",
    body: JSON.stringify({
      entityType: "CATALOG_SOURCE",
      entityId: catalogId,
      contentType: file.type || "image/jpeg",
      sizeBytes: file.size,
    }),
  });
  const put = await fetch(prep.url, {
    method: "PUT",
    headers: { "content-type": file.type || "image/jpeg" },
    body: file,
  });
  if (!put.ok) throw new Error(`Не удалось загрузить файл (${put.status})`);
  return apiFetch<{ id: string }>("/uploads/complete", {
    method: "POST",
    body: JSON.stringify({
      key: prep.key,
      entityType: "CATALOG_SOURCE",
      entityId: catalogId,
      contentType: file.type || "image/jpeg",
    }),
  });
}

export function CatalogPanel({
  enabled,
  businessId: businessIdProp,
  variant = "dashboard",
  onSkip,
  onDone,
}: {
  enabled: boolean;
  businessId?: string;
  variant?: "dashboard" | "onboarding";
  onSkip?: () => void;
  onDone?: () => void;
}) {
  const t = useT();
  const { locale } = useLocale();
  const ctx = useBusiness();
  const businessId = businessIdProp ?? ctx.activeBusinessId;
  const canWrite = canWriteOps(ctx.permissions, ctx.role);
  const qc = useQueryClient();

  const [kind, setKind] = useState<CatalogKind>("MENU");
  const [mode, setMode] = useState<Mode>("manual");
  const [message, setMessage] = useState("");
  const [error, setError] = useState("");
  const [sectionTitle, setSectionTitle] = useState("");
  const [itemTitle, setItemTitle] = useState("");
  const [itemPriceValue, setItemPriceValue] = useState("");
  const [activeSectionId, setActiveSectionId] = useState("");
  const [selectedMediaIds, setSelectedMediaIds] = useState<string[]>([]);
  const [deleteItemId, setDeleteItemId] = useState<{
    sectionId: string;
    itemId: string;
  } | null>(null);
  const [createOpen, setCreateOpen] = useState(false);

  const caps = useQuery({
    queryKey: ["catalog-capabilities"],
    queryFn: () => apiFetch<Capabilities>("/business/catalog-capabilities"),
    enabled,
  });

  const catalogs = useQuery({
    queryKey: ["business", businessId, "catalogs"],
    queryFn: () =>
      apiFetch<Catalog[]>(
        `/businesses/${businessId}/catalogs?includeDraft=true`,
      ),
    enabled: enabled && !!businessId,
  });

  const active = useMemo(() => {
    const list = catalogs.data ?? [];
    return list.find((c) => c.kind === kind) ?? list[0] ?? null;
  }, [catalogs.data, kind]);

  const aiEnabled = caps.data?.aiEnabled ?? false;
  const kinds = caps.data?.kinds ?? ([
    "MENU",
    "PRODUCTS",
    "TREATMENTS",
    "SERVICES_LIST",
    "CUSTOM",
  ] as CatalogKind[]);

  const modeOptions = useMemo(() => {
    const options: Array<{ id: Mode; label: string }> = [
      { id: "manual", label: "Вручную" },
      { id: "photos_only", label: "Только фото" },
    ];
    if (aiEnabled) {
      options.push({ id: "ai_photo", label: "AI с фото" });
    }
    return options;
  }, [aiEnabled]);

  const invalidate = async () => {
    await qc.invalidateQueries({
      queryKey: ["business", businessId, "catalogs"],
    });
  };

  const createCatalog = useMutation({
    mutationFn: () =>
      apiFetch<Catalog>("/business/catalogs", {
        method: "POST",
        body: JSON.stringify({ businessId, kind }),
      }),
    onSuccess: async () => {
      setMessage("Каталог создан");
      setCreateOpen(false);
      await invalidate();
    },
    onError: (e: Error) => setError(e.message),
  });

  const publish = useMutation({
    mutationFn: (catalogId: string) =>
      apiFetch(`/business/catalogs/${catalogId}`, {
        method: "PATCH",
        body: JSON.stringify({ businessId, status: "PUBLISHED" }),
      }),
    onSuccess: async () => {
      setMessage("Опубликовано — гости увидят каталог в приложении");
      await invalidate();
      onDone?.();
    },
    onError: (e: Error) => setError(e.message),
  });

  const addSection = useMutation({
    mutationFn: () =>
      apiFetch(`/business/catalogs/${active!.id}/sections`, {
        method: "POST",
        body: JSON.stringify({
          businessId,
          title: { ru: sectionTitle.trim() },
        }),
      }),
    onSuccess: async () => {
      setSectionTitle("");
      await invalidate();
    },
    onError: (e: Error) => setError(e.message),
  });

  const addItem = useMutation({
    mutationFn: (sectionId: string) => {
      const priceMinor =
        itemPriceValue.trim() === ""
          ? null
          : majorToMinor(itemPriceValue);
      return apiFetch(`/business/catalog-sections/${sectionId}/items`, {
        method: "POST",
        body: JSON.stringify({
          businessId,
          title: { ru: itemTitle.trim() },
          priceMinor,
          currency: "CNY",
        }),
      });
    },
    onSuccess: async () => {
      setItemTitle("");
      setItemPriceValue("");
      await invalidate();
    },
    onError: (e: Error) => setError(e.message),
  });

  const deleteItem = useMutation({
    mutationFn: (itemId: string) =>
      apiFetch(`/business/catalog-items/${itemId}`, {
        method: "DELETE",
        body: JSON.stringify({ businessId }),
      }),
    onSuccess: async () => {
      setDeleteItemId(null);
      await invalidate();
    },
    onError: (e: Error) => setError(e.message),
  });

  const deleteSection = useMutation({
    mutationFn: (sectionId: string) =>
      apiFetch(`/business/catalog-sections/${sectionId}`, {
        method: "DELETE",
        body: JSON.stringify({ businessId }),
      }),
    onSuccess: async () => {
      await invalidate();
    },
    onError: (e: Error) => setError(e.message),
  });

  const uploadPhotos = useMutation({
    mutationFn: async (files: FileList) => {
      if (!active) throw new Error("Сначала создайте каталог");
      const ids: string[] = [];
      for (const file of Array.from(files).slice(0, 4)) {
        const media = await uploadCatalogPhoto(active.id, file);
        ids.push(media.id);
      }
      return ids;
    },
    onSuccess: async (ids) => {
      setSelectedMediaIds((prev) => [...prev, ...ids]);
      setMessage(`Загружено фото: ${ids.length}`);
      await invalidate();
    },
    onError: (e: Error) => setError(e.message),
  });

  const analyze = useMutation({
    mutationFn: () =>
      apiFetch<{ summary?: { sections: number; items: number } }>(
        `/business/catalogs/${active!.id}/analyze`,
        {
          method: "POST",
          body: JSON.stringify({
            businessId,
            mediaIds: selectedMediaIds.length
              ? selectedMediaIds
              : (active?.photos ?? []).map((p) => p.id),
            replace: true,
          }),
        },
      ),
    onSuccess: async (result) => {
      setMessage(
        `Разбор завершён: ${result.summary?.sections ?? 0} разделов, ${result.summary?.items ?? 0} позиций. Проверьте и опубликуйте.`,
      );
      await invalidate();
    },
    onError: (e: Error) => setError(e.message),
  });

  const list = catalogs.data ?? [];

  return (
    <div className="space-y-5">
      {variant === "dashboard" ? (
        <PageHeader
          title={t("pages.catalog.title")}
          description={t("pages.catalog.subtitle")}
          actions={
            canWrite && !active ? (
              <Button
                type="button"
                className="h-10 w-auto rounded-xl px-4"
                onClick={() => setCreateOpen(true)}
              >
                <Plus className="h-4 w-4" aria-hidden />
                Создать каталог
              </Button>
            ) : canWrite && active && active.status !== "PUBLISHED" ? (
              <Button
                type="button"
                className="h-10 w-auto rounded-xl px-4"
                disabled={publish.isPending}
                onClick={() => publish.mutate(active.id)}
              >
                Опубликовать
              </Button>
            ) : null
          }
        />
      ) : (
        <div className="space-y-1">
          <h2 className="m-0 text-xl font-semibold tracking-tight">
            Меню или прайс
          </h2>
          <p className="m-0 text-sm text-muted-foreground">
            Можно добавить позиции вручную или загрузить фото. Этот шаг можно
            пропустить.
          </p>
        </div>
      )}

      <Card className="overflow-hidden rounded-2xl border-border shadow-sm">
        <div className="space-y-3 border-b border-border p-3 sm:p-4">
          <div className="flex flex-col gap-3 lg:flex-row lg:items-center lg:justify-between">
            <div className="space-y-1">
              <Label htmlFor="catalog-kind">Тип каталога</Label>
              <select
                id="catalog-kind"
                className="auth-input h-11 min-w-[14rem] rounded-xl border border-border bg-background px-3 text-sm"
                value={kind}
                onChange={(event) =>
                  setKind(event.target.value as CatalogKind)
                }
              >
                {kinds.map((value) => (
                  <option key={value} value={value}>
                    {formatCatalogKind(value)}
                  </option>
                ))}
              </select>
            </div>
            <SegmentedControl
              value={modeOptions.some((o) => o.id === mode) ? mode : "manual"}
              onChange={(value) => setMode(value)}
              options={modeOptions}
            />
          </div>
        </div>

        {catalogs.isLoading ? <TableSkeleton rows={4} /> : null}

        {catalogs.isError ? (
          <div className="p-4">
            <ErrorState
              message={
                catalogs.error instanceof Error
                  ? catalogs.error.message
                  : "Не удалось загрузить каталог."
              }
              onRetry={() => void catalogs.refetch()}
            />
          </div>
        ) : null}

        {!catalogs.isLoading && !catalogs.isError && !active ? (
          <EmptyState
            icon={BookOpen}
            title="Каталога пока нет"
            description="Создайте каталог, чтобы гости видели меню или прайс в приложении."
            actionLabel={canWrite ? "Создать каталог" : undefined}
            onAction={canWrite ? () => setCreateOpen(true) : undefined}
          />
        ) : null}

        {!catalogs.isLoading && !catalogs.isError && active ? (
          <div className="space-y-4 p-3 sm:p-4">
            <div className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-border bg-muted/30 px-4 py-3">
              <div>
                <div className="font-semibold text-foreground">
                  {pickLocalized(active.title, "", locale) ||
                    formatCatalogKind(active.kind)}
                </div>
                <div className="mt-1 text-sm text-muted-foreground">
                  {formatCatalogKind(active.kind)}
                </div>
              </div>
              <StatusBadge
                tone={
                  active.status === "PUBLISHED"
                    ? "success"
                    : active.status === "DRAFT"
                      ? "info"
                      : "neutral"
                }
              >
                {formatCatalogStatus(active.status)}
              </StatusBadge>
            </div>

            {(mode === "ai_photo" || mode === "photos_only") && canWrite ? (
              <section className="space-y-3 rounded-xl border border-border p-4">
                <h3 className="m-0 text-sm font-semibold">
                  {mode === "ai_photo"
                    ? "Фото для разбора"
                    : "Фото меню / прайса"}
                </h3>
                <p className="m-0 text-sm text-muted-foreground">
                  {mode === "ai_photo"
                    ? "Загрузите до 4 чётких фото. Система извлечёт разделы и цены — потом можно поправить вручную."
                    : "Гости увидят эти фото в приложении даже без разбора позиций."}
                </p>
                <Input
                  type="file"
                  accept="image/jpeg,image/png,image/webp"
                  multiple
                  className="h-auto py-2"
                  onChange={(event) => {
                    if (event.target.files?.length) {
                      setError("");
                      uploadPhotos.mutate(event.target.files);
                    }
                  }}
                />
                {(active.photos ?? []).length > 0 ? (
                  <div className="grid grid-cols-2 gap-2 sm:grid-cols-4">
                    {(active.photos ?? []).map((photo) => (
                      // eslint-disable-next-line @next/next/no-img-element
                      <img
                        key={photo.id}
                        src={photo.url}
                        alt=""
                        className="h-24 w-full rounded-lg object-cover"
                      />
                    ))}
                  </div>
                ) : null}
                {mode === "ai_photo" && aiEnabled ? (
                  <Button
                    type="button"
                    className="h-10 w-auto"
                    disabled={
                      analyze.isPending || (active.photos ?? []).length === 0
                    }
                    onClick={() => {
                      setError("");
                      analyze.mutate();
                    }}
                  >
                    {analyze.isPending ? "Разбираем…" : "Разобрать фото"}
                  </Button>
                ) : null}
              </section>
            ) : null}

            {(mode === "manual" || mode === "ai_photo") && (
              <section className="space-y-4">
                {canWrite ? (
                  <form
                    className="flex flex-col gap-2 sm:flex-row"
                    onSubmit={(event) => {
                      event.preventDefault();
                      if (sectionTitle.trim()) {
                        setError("");
                        addSection.mutate();
                      }
                    }}
                  >
                    <Input
                      className="rounded-xl"
                      placeholder="Новый раздел (например, Напитки)"
                      value={sectionTitle}
                      onChange={(event) =>
                        setSectionTitle(event.target.value)
                      }
                    />
                    <Button
                      type="submit"
                      className="h-11 w-auto shrink-0 rounded-xl px-4"
                      disabled={!sectionTitle.trim() || addSection.isPending}
                    >
                      Добавить раздел
                    </Button>
                  </form>
                ) : null}

                {(active.sections ?? []).length === 0 ? (
                  <EmptyState
                    icon={BookOpen}
                    title="Разделов пока нет"
                    description="Добавьте раздел и позиции вручную."
                    className="py-8"
                  />
                ) : (
                  (active.sections ?? []).map((section) => (
                    <article
                      key={section.id}
                      className="rounded-xl border border-border p-4"
                    >
                      <div className="mb-3 flex items-center justify-between gap-2">
                        <h3 className="m-0 text-base font-semibold">
                          {pickLocalized(section.title, "", locale)}
                        </h3>
                        {canWrite ? (
                          <Button
                            type="button"
                            variant="ghost"
                            size="icon"
                            className="h-9 w-9 text-destructive"
                            aria-label="Удалить раздел"
                            onClick={() => deleteSection.mutate(section.id)}
                          >
                            <Trash2 className="h-4 w-4" />
                          </Button>
                        ) : null}
                      </div>
                      <ul className="m-0 space-y-2 p-0 list-none">
                        {(section.items ?? []).map((item) => (
                          <li
                            key={item.id}
                            className="flex items-center justify-between gap-3 rounded-lg bg-muted/40 px-3 py-2 text-sm"
                          >
                            <span className="font-medium text-foreground">
                              {pickLocalized(item.title, "", locale)}
                            </span>
                            <div className="flex items-center gap-2">
                              <b className="font-semibold">
                                {formatCurrencyFromMinorUnits(
                                  itemPrice(item),
                                  item.currency ?? "CNY",
                                )}
                              </b>
                              {canWrite ? (
                                <Button
                                  type="button"
                                  variant="ghost"
                                  size="icon"
                                  className="h-8 w-8 text-destructive"
                                  aria-label="Удалить позицию"
                                  onClick={() =>
                                    setDeleteItemId({
                                      sectionId: section.id,
                                      itemId: item.id,
                                    })
                                  }
                                >
                                  <Trash2 className="h-3.5 w-3.5" />
                                </Button>
                              ) : null}
                            </div>
                          </li>
                        ))}
                      </ul>
                      {canWrite ? (
                        <form
                          className="mt-3 grid gap-2 sm:grid-cols-[1fr_7rem_auto]"
                          onSubmit={(event) => {
                            event.preventDefault();
                            setActiveSectionId(section.id);
                            if (itemTitle.trim()) {
                              setError("");
                              addItem.mutate(section.id);
                            }
                          }}
                        >
                          <Input
                            placeholder="Позиция"
                            value={
                              activeSectionId === section.id || !activeSectionId
                                ? itemTitle
                                : ""
                            }
                            onFocus={() => setActiveSectionId(section.id)}
                            onChange={(event) => {
                              setActiveSectionId(section.id);
                              setItemTitle(event.target.value);
                            }}
                          />
                          <Input
                            placeholder="Цена"
                            inputMode="decimal"
                            value={
                              activeSectionId === section.id
                                ? itemPriceValue
                                : ""
                            }
                            onFocus={() => setActiveSectionId(section.id)}
                            onChange={(event) => {
                              setActiveSectionId(section.id);
                              setItemPriceValue(event.target.value);
                            }}
                          />
                          <Button
                            type="submit"
                            className="h-11 w-auto rounded-xl px-4"
                            disabled={
                              !itemTitle.trim() ||
                              activeSectionId !== section.id ||
                              addItem.isPending
                            }
                          >
                            Добавить
                          </Button>
                        </form>
                      ) : null}
                    </article>
                  ))
                )}
              </section>
            )}

            {list.length > 1 ? (
              <p className="m-0 text-xs text-muted-foreground">
                Всего каталогов: {list.length}
              </p>
            ) : null}
          </div>
        ) : null}
      </Card>

      {message ? (
        <p className="m-0 rounded-xl border border-emerald-500/30 bg-emerald-500/10 px-4 py-3 text-sm text-emerald-800 dark:text-emerald-300">
          {message}
        </p>
      ) : null}
      {error ? (
        <p className="m-0 rounded-xl border border-destructive/30 bg-destructive/5 px-4 py-3 text-sm text-destructive">
          {error}
        </p>
      ) : null}

      {variant === "onboarding" ? (
        <div className="flex flex-wrap justify-end gap-2">
          <Button
            type="button"
            variant="outline"
            className="h-10 w-auto"
            onClick={() => onSkip?.()}
          >
            Пропустить
          </Button>
          <Button
            type="button"
            className="h-10 w-auto"
            disabled={publish.isPending}
            onClick={() => {
              if (!active) {
                onDone?.();
                return;
              }
              if (active.status === "PUBLISHED") onDone?.();
              else publish.mutate(active.id);
            }}
          >
            {active?.status === "PUBLISHED"
              ? "Продолжить"
              : "Опубликовать и продолжить"}
          </Button>
        </div>
      ) : null}

      <FormDialog
        open={createOpen}
        onClose={() => setCreateOpen(false)}
        title="Создать каталог"
        description={`Будет создан каталог типа «${formatCatalogKind(kind)}».`}
        footer={
          <>
            <Button
              type="button"
              variant="outline"
              className="h-10 w-auto"
              onClick={() => setCreateOpen(false)}
            >
              Отмена
            </Button>
            <Button
              type="button"
              className="h-10 w-auto"
              disabled={!businessId || createCatalog.isPending}
              onClick={() => {
                setError("");
                createCatalog.mutate();
              }}
            >
              {createCatalog.isPending ? "Создаём…" : "Создать"}
            </Button>
          </>
        }
      >
        <p className="m-0 text-sm text-muted-foreground">
          После создания можно добавить разделы и позиции.
        </p>
      </FormDialog>

      <ConfirmActionDialog
        open={Boolean(deleteItemId)}
        onClose={() => setDeleteItemId(null)}
        onConfirm={() => {
          if (deleteItemId) deleteItem.mutate(deleteItemId.itemId);
        }}
        title="Удалить позицию?"
        description="Позиция будет удалена из каталога."
        confirmLabel="Удалить"
        destructive
        busy={deleteItem.isPending}
      />
    </div>
  );
}
