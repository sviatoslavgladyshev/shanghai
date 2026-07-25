"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useMemo, useState } from "react";
import { apiFetch } from "@/lib/api";
import { useBusiness } from "@/lib/business-context";

type CatalogKind = "MENU" | "PRODUCTS" | "TREATMENTS" | "SERVICES_LIST" | "CUSTOM";
type Localized = Record<string, string>;

type CatalogItem = {
  id: string;
  title: Localized;
  description?: Localized;
  price_minor?: number | null;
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
  business_id: string;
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

const kindLabels: Record<CatalogKind, string> = {
  MENU: "Меню (ресторан / кафе)",
  PRODUCTS: "Товары (магазин)",
  TREATMENTS: "Процедуры (спа / клиника)",
  SERVICES_LIST: "Список услуг",
  CUSTOM: "Свой каталог",
};

function pickText(value?: Localized) {
  if (!value) return "";
  return value.ru || value.en || value["zh-Hans"] || Object.values(value)[0] || "";
}

function formatPrice(minor?: number | null, currency = "CNY") {
  if (minor == null) return "—";
  const amount = (minor / 100).toFixed(minor % 100 === 0 ? 0 : 2);
  return currency === "CNY" ? `¥${amount}` : `${amount} ${currency}`;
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
  if (!put.ok) throw new Error(`Upload failed (${put.status})`);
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
  const ctx = useBusiness();
  const businessId = businessIdProp ?? ctx.activeBusinessId;
  const qc = useQueryClient();
  const [kind, setKind] = useState<CatalogKind>("MENU");
  const [mode, setMode] = useState<"manual" | "ai_photo" | "photos_only">("manual");
  const [message, setMessage] = useState("");
  const [error, setError] = useState("");
  const [sectionTitle, setSectionTitle] = useState("");
  const [itemTitle, setItemTitle] = useState("");
  const [itemPrice, setItemPrice] = useState("");
  const [activeSectionId, setActiveSectionId] = useState<string>("");
  const [selectedMediaIds, setSelectedMediaIds] = useState<string[]>([]);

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

  const createCatalog = useMutation({
    mutationFn: () =>
      apiFetch<Catalog>("/business/catalogs", {
        method: "POST",
        body: JSON.stringify({ businessId, kind }),
      }),
    onSuccess: async () => {
      setMessage("Каталог создан");
      await qc.invalidateQueries({ queryKey: ["business", businessId, "catalogs"] });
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
      setMessage("Опубликовано — гости увидят это в приложении");
      await qc.invalidateQueries({ queryKey: ["business", businessId, "catalogs"] });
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
          title: { ru: sectionTitle, en: sectionTitle },
        }),
      }),
    onSuccess: async () => {
      setSectionTitle("");
      await qc.invalidateQueries({ queryKey: ["business", businessId, "catalogs"] });
    },
    onError: (e: Error) => setError(e.message),
  });

  const addItem = useMutation({
    mutationFn: (sectionId: string) => {
      const yuan = Number(itemPrice.replace(",", "."));
      const priceMinor =
        itemPrice.trim() === "" || Number.isNaN(yuan) ? null : Math.round(yuan * 100);
      return apiFetch(`/business/catalog-sections/${sectionId}/items`, {
        method: "POST",
        body: JSON.stringify({
          businessId,
          title: { ru: itemTitle, en: itemTitle },
          priceMinor,
          currency: "CNY",
        }),
      });
    },
    onSuccess: async () => {
      setItemTitle("");
      setItemPrice("");
      await qc.invalidateQueries({ queryKey: ["business", businessId, "catalogs"] });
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
      await qc.invalidateQueries({ queryKey: ["business", businessId, "catalogs"] });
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
        `AI разобрал меню: ${result.summary?.sections ?? 0} разделов, ${result.summary?.items ?? 0} позиций. Проверьте и опубликуйте.`,
      );
      await qc.invalidateQueries({ queryKey: ["business", businessId, "catalogs"] });
    },
    onError: (e: Error) => setError(e.message),
  });

  const aiEnabled = caps.data?.aiEnabled ?? false;

  return (
    <div className={`catalog-panel ${variant}`}>
      {variant === "onboarding" && (
        <div className="catalog-intro">
          <h2>Меню или прайс (необязательно)</h2>
          <p>
            Можно загрузить фото меню / прайса или добавить позиции вручную.
            Этот шаг можно пропустить и настроить позже в разделе «Каталог».
          </p>
        </div>
      )}

      <div className="catalog-toolbar">
        <label>
          Тип
          <select
            className="input"
            value={kind}
            onChange={(e) => setKind(e.target.value as CatalogKind)}
          >
            {(caps.data?.kinds ?? (Object.keys(kindLabels) as CatalogKind[])).map((k) => (
              <option key={k} value={k}>
                {kindLabels[k]}
              </option>
            ))}
          </select>
        </label>
        <div className="segments">
          <button
            type="button"
            className={mode === "manual" ? "active" : ""}
            onClick={() => setMode("manual")}
          >
            Вручную
          </button>
          <button
            type="button"
            className={mode === "photos_only" ? "active" : ""}
            onClick={() => setMode("photos_only")}
          >
            Только фото
          </button>
          <button
            type="button"
            className={mode === "ai_photo" ? "active" : ""}
            disabled={!aiEnabled}
            title={aiEnabled ? "Разобрать фото через AI" : "OpenAI не настроен"}
            onClick={() => aiEnabled && setMode("ai_photo")}
          >
            AI с фото{!aiEnabled ? " (выкл.)" : ""}
          </button>
        </div>
      </div>

      {!aiEnabled && mode !== "ai_photo" && (
        <p className="auth-alert info">
          AI-разбор выключен (нет OPENAI_API_KEY). Доступны ручное заполнение и галерея фото.
        </p>
      )}

      {!active ? (
        <section className="panel">
          <p>Пока нет каталога этого типа.</p>
          <button
            className="button"
            type="button"
            disabled={!businessId || createCatalog.isPending}
            onClick={() => createCatalog.mutate()}
          >
            {createCatalog.isPending ? "Создаём…" : "Создать каталог"}
          </button>
        </section>
      ) : (
        <>
          <section className="panel catalog-status">
            <div>
              <b>{pickText(active.title) || kindLabels[active.kind]}</b>
              <span className={`badge ${active.status.toLowerCase()}`}>{active.status}</span>
            </div>
            <div className="actions">
              {active.status !== "PUBLISHED" && (
                <button
                  className="button"
                  type="button"
                  disabled={publish.isPending}
                  onClick={() => publish.mutate(active.id)}
                >
                  Опубликовать
                </button>
              )}
            </div>
          </section>

          {(mode === "ai_photo" || mode === "photos_only") && (
            <section className="panel">
              <h2>{mode === "ai_photo" ? "Фото для AI" : "Фото меню / прайса"}</h2>
              <p className="scan-hint">
                {mode === "ai_photo"
                  ? "Загрузите до 4 чётких фото. AI извлечёт разделы и цены — потом можно поправить вручную."
                  : "Гости увидят эти фото в приложении даже без разбора позиций."}
              </p>
              <input
                type="file"
                accept="image/jpeg,image/png,image/webp"
                multiple
                onChange={(e) => {
                  if (e.target.files?.length) uploadPhotos.mutate(e.target.files);
                }}
              />
              <div className="catalog-photo-grid">
                {(active.photos ?? []).map((photo) => (
                  // eslint-disable-next-line @next/next/no-img-element
                  <img key={photo.id} src={photo.url} alt="" />
                ))}
              </div>
              {mode === "ai_photo" && (
                <button
                  className="button"
                  type="button"
                  disabled={analyze.isPending || (active.photos ?? []).length === 0}
                  onClick={() => {
                    setError("");
                    analyze.mutate();
                  }}
                >
                  {analyze.isPending ? "AI разбирает…" : "Разобрать фото через AI"}
                </button>
              )}
            </section>
          )}

          {(mode === "manual" || mode === "ai_photo") && (
            <section className="panel">
              <h2>Разделы и позиции</h2>
              <form
                className="catalog-inline-form"
                onSubmit={(e) => {
                  e.preventDefault();
                  if (sectionTitle.trim()) addSection.mutate();
                }}
              >
                <input
                  className="input"
                  placeholder="Новый раздел (например, Напитки)"
                  value={sectionTitle}
                  onChange={(e) => setSectionTitle(e.target.value)}
                />
                <button className="button" type="submit" disabled={!sectionTitle.trim()}>
                  Добавить раздел
                </button>
              </form>

              {(active.sections ?? []).map((section) => (
                <article className="catalog-section" key={section.id}>
                  <h3>{pickText(section.title)}</h3>
                  <ul>
                    {(section.items ?? []).map((item) => (
                      <li key={item.id}>
                        <span>{pickText(item.title)}</span>
                        <b>{formatPrice(item.price_minor, item.currency)}</b>
                      </li>
                    ))}
                  </ul>
                  <form
                    className="catalog-inline-form"
                    onSubmit={(e) => {
                      e.preventDefault();
                      setActiveSectionId(section.id);
                      if (itemTitle.trim()) addItem.mutate(section.id);
                    }}
                  >
                    <input
                      className="input"
                      placeholder="Позиция"
                      value={activeSectionId === section.id || !activeSectionId ? itemTitle : ""}
                      onFocus={() => setActiveSectionId(section.id)}
                      onChange={(e) => {
                        setActiveSectionId(section.id);
                        setItemTitle(e.target.value);
                      }}
                    />
                    <input
                      className="input"
                      placeholder="Цена ¥"
                      value={activeSectionId === section.id ? itemPrice : ""}
                      onFocus={() => setActiveSectionId(section.id)}
                      onChange={(e) => {
                        setActiveSectionId(section.id);
                        setItemPrice(e.target.value);
                      }}
                    />
                    <button
                      className="button"
                      type="submit"
                      disabled={!itemTitle.trim() || activeSectionId !== section.id}
                    >
                      Добавить
                    </button>
                  </form>
                </article>
              ))}
            </section>
          )}
        </>
      )}

      {message && <p className="auth-alert success">{message}</p>}
      {error && <p className="auth-alert error">{error}</p>}

      {variant === "onboarding" && (
        <div className="catalog-onboarding-actions">
          <button className="button" type="button" onClick={() => onSkip?.()}>
            Пропустить
          </button>
          <button
            className="button"
            type="button"
            disabled={!active || publish.isPending}
            onClick={() => {
              if (!active) {
                onDone?.();
                return;
              }
              if (active.status === "PUBLISHED") onDone?.();
              else publish.mutate(active.id);
            }}
          >
            {active?.status === "PUBLISHED" ? "Продолжить" : "Опубликовать и продолжить"}
          </button>
        </div>
      )}
    </div>
  );
}
