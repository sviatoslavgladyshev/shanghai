"use client";

import { useMemo, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { BookOpen, FileSpreadsheet, FileText, Plus, Trash2, Upload } from "lucide-react";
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

type CatalogMedia = {
  id: string;
  url: string;
  mimeType?: string | null;
  sizeBytes?: number | null;
};

type Catalog = {
  id: string;
  business_id?: string;
  businessId?: string;
  kind: CatalogKind;
  title: Localized;
  description?: Localized;
  status: "DRAFT" | "PUBLISHED" | "ARCHIVED";
  photos?: CatalogMedia[];
  sections: CatalogSection[];
};

type Capabilities = {
  aiEnabled: boolean;
  modes: string[];
  kinds: CatalogKind[];
};

type Mode = "manual" | "ai_photo" | "photos_only";

const CATALOG_ACCEPT =
  ".jpg,.jpeg,.png,.webp,.pdf,.doc,.docx,.xls,.xlsx,image/jpeg,image/png,image/webp,application/pdf,application/msword,application/vnd.openxmlformats-officedocument.wordprocessingml.document,application/vnd.ms-excel,application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";

const CATALOG_MIME = new Set([
  "image/jpeg",
  "image/png",
  "image/webp",
  "application/pdf",
  "application/msword",
  "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
  "application/vnd.ms-excel",
  "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
]);

function itemPrice(item: CatalogItem) {
  return item.price_minor ?? item.priceMinor ?? null;
}

function isImageMime(mime?: string | null) {
  // Legacy catalog media was images-only; treat missing mime as image.
  if (!mime) return true;
  return mime.startsWith("image/");
}

function mediaLabel(mime?: string | null) {
  if (!mime) return "Файл";
  if (mime.includes("pdf")) return "PDF";
  if (mime.includes("sheet") || mime.includes("excel")) return "Excel";
  if (mime.includes("word") || mime.includes("msword")) return "Word";
  if (mime.startsWith("image/")) return "Фото";
  return "Файл";
}

function guessContentType(file: File) {
  if (file.type && CATALOG_MIME.has(file.type)) return file.type;
  const name = file.name.toLowerCase();
  if (name.endsWith(".pdf")) return "application/pdf";
  if (name.endsWith(".doc")) return "application/msword";
  if (name.endsWith(".docx")) {
    return "application/vnd.openxmlformats-officedocument.wordprocessingml.document";
  }
  if (name.endsWith(".xls")) return "application/vnd.ms-excel";
  if (name.endsWith(".xlsx")) {
    return "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
  }
  if (name.endsWith(".png")) return "image/png";
  if (name.endsWith(".webp")) return "image/webp";
  if (name.endsWith(".jpg") || name.endsWith(".jpeg")) return "image/jpeg";
  return file.type || "application/octet-stream";
}

async function uploadCatalogFile(catalogId: string, file: File) {
  const contentType = guessContentType(file);
  if (!CATALOG_MIME.has(contentType)) {
    throw new Error(
      `Неподдерживаемый файл «${file.name}». Можно: фото, PDF, Word, Excel.`,
    );
  }
  if (file.size > 25 * 1024 * 1024) {
    throw new Error("Файл слишком большой (до 25 МБ).");
  }
  const prep = await apiFetch<{ key: string; url: string }>("/uploads", {
    method: "POST",
    body: JSON.stringify({
      entityType: "CATALOG_SOURCE",
      entityId: catalogId,
      contentType,
      sizeBytes: file.size,
    }),
  });
  const put = await fetch(prep.url, {
    method: "PUT",
    headers: { "content-type": contentType },
    body: file,
  });
  if (!put.ok) throw new Error(`Не удалось загрузить файл (${put.status})`);
  return apiFetch<{ id: string }>("/uploads/complete", {
    method: "POST",
    body: JSON.stringify({
      key: prep.key,
      entityType: "CATALOG_SOURCE",
      entityId: catalogId,
      contentType,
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
      { id: "manual", label: "Вручную + файлы" },
      { id: "photos_only", label: "Только файлы" },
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

  const uploadFiles = useMutation({
    mutationFn: async (files: FileList) => {
      if (!active) throw new Error("Сначала создайте каталог");
      const limit = mode === "ai_photo" ? 4 : 12;
      const ids: string[] = [];
      for (const file of Array.from(files).slice(0, limit)) {
        const media = await uploadCatalogFile(active.id, file);
        ids.push(media.id);
      }
      return ids;
    },
    onSuccess: async (ids) => {
      setSelectedMediaIds((prev) => [...prev, ...ids]);
      setMessage(
        ids.length === 1
          ? "Файл загружен — гости увидят его после публикации"
          : `Загружено файлов: ${ids.length}`,
      );
      await invalidate();
    },
    onError: (e: Error) => setError(e.message),
  });

  const analyze = useMutation({
    mutationFn: () => {
      const imageIds = (active?.photos ?? [])
        .filter((p) => isImageMime(p.mimeType))
        .map((p) => p.id);
      const mediaIds = selectedMediaIds.length
        ? selectedMediaIds.filter((id) =>
            (active?.photos ?? []).some(
              (p) => p.id === id && isImageMime(p.mimeType),
            ),
          )
        : imageIds;
      return apiFetch<{ summary?: { sections: number; items: number } }>(
        `/business/catalogs/${active!.id}/analyze`,
        {
          method: "POST",
          body: JSON.stringify({
            businessId,
            mediaIds: mediaIds.length ? mediaIds : imageIds,
            replace: true,
          }),
        },
      );
    },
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
            Загрузите PDF, Excel, Word или фото меню — либо добавьте позиции
            вручную. Этот шаг можно пропустить.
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

            {canWrite ? (
              <section className="space-y-3 rounded-xl border border-dashed border-border bg-muted/20 p-4">
                <div className="flex flex-wrap items-start justify-between gap-3">
                  <div className="space-y-1">
                    <h3 className="m-0 flex items-center gap-2 text-sm font-semibold">
                      <Upload className="h-4 w-4" aria-hidden />
                      Загрузить меню / прайс
                    </h3>
                    <p className="m-0 text-sm text-muted-foreground">
                      PDF, Excel, Word или фото. Гости откроют файл в приложении
                      после публикации
                      {mode === "ai_photo"
                        ? ". Для AI нужны чёткие фото (до 4)."
                        : "."}
                    </p>
                  </div>
                  <Label
                    htmlFor="catalog-file-upload"
                    className="inline-flex h-10 cursor-pointer items-center gap-2 rounded-xl border border-border bg-background px-4 text-sm font-medium text-foreground shadow-sm transition hover:bg-muted"
                  >
                    <Upload className="h-4 w-4" aria-hidden />
                    {uploadFiles.isPending ? "Загрузка…" : "Выбрать файлы"}
                  </Label>
                  <input
                    id="catalog-file-upload"
                    type="file"
                    accept={
                      mode === "ai_photo"
                        ? "image/jpeg,image/png,image/webp"
                        : CATALOG_ACCEPT
                    }
                    multiple
                    className="sr-only"
                    disabled={uploadFiles.isPending}
                    onChange={(event) => {
                      if (event.target.files?.length) {
                        setError("");
                        uploadFiles.mutate(event.target.files);
                        event.target.value = "";
                      }
                    }}
                  />
                </div>

                {(active.photos ?? []).length > 0 ? (
                  <div className="grid grid-cols-2 gap-2 sm:grid-cols-3 lg:grid-cols-4">
                    {(active.photos ?? []).map((media) => {
                      const mime = media.mimeType ?? "";
                      const label = mediaLabel(mime);
                      if (isImageMime(mime)) {
                        return (
                          // eslint-disable-next-line @next/next/no-img-element
                          <a
                            key={media.id}
                            href={media.url}
                            target="_blank"
                            rel="noreferrer"
                            className="block overflow-hidden rounded-lg border border-border"
                          >
                            <img
                              src={media.url}
                              alt=""
                              className="h-28 w-full object-cover"
                            />
                          </a>
                        );
                      }
                      const Icon =
                        mime.includes("sheet") || mime.includes("excel")
                          ? FileSpreadsheet
                          : FileText;
                      return (
                        <a
                          key={media.id}
                          href={media.url}
                          target="_blank"
                          rel="noreferrer"
                          className="flex min-h-28 flex-col items-start justify-between gap-2 rounded-lg border border-border bg-background p-3 text-sm transition hover:bg-muted/50"
                        >
                          <Icon className="h-5 w-5 text-muted-foreground" />
                          <div>
                            <div className="font-medium text-foreground">
                              {label}
                            </div>
                            <div className="text-xs text-muted-foreground">
                              Открыть файл
                            </div>
                          </div>
                        </a>
                      );
                    })}
                  </div>
                ) : (
                  <p className="m-0 text-sm text-muted-foreground">
                    Файлов пока нет — загрузите меню одним кликом выше.
                  </p>
                )}

                {mode === "ai_photo" && aiEnabled ? (
                  <Button
                    type="button"
                    className="h-10 w-auto"
                    disabled={
                      analyze.isPending ||
                      !(active.photos ?? []).some((p) =>
                        isImageMime(p.mimeType),
                      )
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
                <div className="space-y-1">
                  <h3 className="m-0 text-sm font-semibold">
                    Позиции вручную
                  </h3>
                  <p className="m-0 text-sm text-muted-foreground">
                    Добавьте разделы и блюда/услуги с ценами — можно вместе с
                    загруженным файлом.
                  </p>
                </div>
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
                    description="Загрузите файл меню выше или добавьте раздел и позиции вручную."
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
                      <ul className="m-0 list-none space-y-2 p-0">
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
          После создания загрузите PDF/фото меню или добавьте позиции вручную.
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
