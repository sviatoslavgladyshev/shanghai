"use client";

import { useMemo, useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Megaphone, Plus, Search } from "lucide-react";
import { PageHeader } from "@/components/shared/page-header";
import {
  EmptyState,
  ErrorState,
  StatusBadge,
  TableSkeleton,
} from "@/components/shared/empty-state";
import { ConfirmActionDialog, FormDialog } from "@/components/shared/form-dialog";
import { Button, Card, Input, Label } from "@/components/ui";
import { apiFetch } from "@/lib/api";
import { useBusiness } from "@/lib/business-context";
import { canWriteOps } from "@/lib/permissions";
import { uploadViaPresign } from "@/lib/media-upload";
import { cn } from "@/lib/utils";

type PostKind = "announcement" | "event" | "promo";
type PostStatus = "draft" | "published" | "archived";

type BusinessPost = {
  id: string;
  kind: PostKind;
  title: string;
  body: string;
  imageUrl?: string | null;
  linkUrl?: string | null;
  startsAt?: string | null;
  endsAt?: string | null;
  locationText?: string | null;
  status: PostStatus;
  publishedAt?: string | null;
};

const emptyForm = {
  kind: "announcement" as PostKind,
  title: "",
  body: "",
  linkUrl: "",
  startsAt: "",
  endsAt: "",
  locationText: "",
};

function kindLabel(kind: PostKind) {
  return kind === "event"
    ? "Событие"
    : kind === "promo"
      ? "Промо"
      : "Объявление";
}

function statusTone(status: PostStatus) {
  if (status === "published") return "success" as const;
  if (status === "archived") return "neutral" as const;
  return "warning" as const;
}

function toLocalInput(iso?: string | null) {
  if (!iso) return "";
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return "";
  const pad = (n: number) => String(n).padStart(2, "0");
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}T${pad(date.getHours())}:${pad(date.getMinutes())}`;
}

function toIso(local: string) {
  if (!local.trim()) return null;
  const date = new Date(local);
  if (Number.isNaN(date.getTime())) return null;
  return date.toISOString();
}

export function PostsPanel({ enabled }: { enabled: boolean }) {
  const business = useBusiness();
  const businessId = business.activeBusinessId;
  const qc = useQueryClient();
  const canWrite = canWriteOps(business.permissions, business.role);

  const [search, setSearch] = useState("");
  const [dialogOpen, setDialogOpen] = useState(false);
  const [editing, setEditing] = useState<BusinessPost | null>(null);
  const [form, setForm] = useState(emptyForm);
  const [deleteId, setDeleteId] = useState<string | null>(null);
  const [imageFile, setImageFile] = useState<File | null>(null);
  const [error, setError] = useState("");

  const posts = useQuery({
    queryKey: ["business", businessId, "posts"],
    queryFn: () =>
      apiFetch<BusinessPost[]>(
        `/businesses/${businessId}/posts?includeDrafts=true`,
      ),
    enabled: enabled && !!businessId,
  });

  const filtered = useMemo(() => {
    const needle = search.trim().toLowerCase();
    return (posts.data ?? []).filter((row) => {
      if (!needle) return true;
      return (
        row.title.toLowerCase().includes(needle) ||
        row.body.toLowerCase().includes(needle) ||
        kindLabel(row.kind).toLowerCase().includes(needle)
      );
    });
  }, [posts.data, search]);

  function openCreate() {
    setEditing(null);
    setForm(emptyForm);
    setImageFile(null);
    setError("");
    setDialogOpen(true);
  }

  function openEdit(row: BusinessPost) {
    setEditing(row);
    setForm({
      kind: row.kind,
      title: row.title,
      body: row.body,
      linkUrl: row.linkUrl ?? "",
      startsAt: toLocalInput(row.startsAt),
      endsAt: toLocalInput(row.endsAt),
      locationText: row.locationText ?? "",
    });
    setImageFile(null);
    setError("");
    setDialogOpen(true);
  }

  const save = useMutation({
    mutationFn: async () => {
      const payload = {
        kind: form.kind,
        title: form.title.trim(),
        body: form.body.trim(),
        linkUrl: form.linkUrl.trim() || null,
        startsAt: toIso(form.startsAt),
        endsAt: toIso(form.endsAt),
        locationText: form.locationText.trim() || null,
      };
      let post: BusinessPost;
      if (editing) {
        post = await apiFetch<BusinessPost>(
          `/businesses/${businessId}/posts/${editing.id}`,
          { method: "PATCH", body: JSON.stringify(payload) },
        );
      } else {
        post = await apiFetch<BusinessPost>(`/businesses/${businessId}/posts`, {
          method: "POST",
          body: JSON.stringify({ ...payload, status: "draft" }),
        });
      }
      if (imageFile) {
        await uploadViaPresign({
          file: imageFile,
          presignPath: `/businesses/${businessId}/posts/${post.id}/image/presign`,
          confirmPath: `/businesses/${businessId}/posts/${post.id}/image`,
        });
      }
      return post;
    },
    onSuccess: async () => {
      setDialogOpen(false);
      await qc.invalidateQueries({ queryKey: ["business", businessId, "posts"] });
    },
    onError: (caught) =>
      setError(caught instanceof Error ? caught.message : "Не удалось сохранить"),
  });

  const publish = useMutation({
    mutationFn: (postId: string) =>
      apiFetch(`/businesses/${businessId}/posts/${postId}/publish`, {
        method: "POST",
        body: "{}",
      }),
    onSuccess: () =>
      qc.invalidateQueries({ queryKey: ["business", businessId, "posts"] }),
  });

  const archive = useMutation({
    mutationFn: (postId: string) =>
      apiFetch(`/businesses/${businessId}/posts/${postId}/archive`, {
        method: "POST",
        body: "{}",
      }),
    onSuccess: () =>
      qc.invalidateQueries({ queryKey: ["business", businessId, "posts"] }),
  });

  const remove = useMutation({
    mutationFn: (postId: string) =>
      apiFetch(`/businesses/${businessId}/posts/${postId}`, {
        method: "DELETE",
      }),
    onSuccess: async () => {
      setDeleteId(null);
      await qc.invalidateQueries({ queryKey: ["business", businessId, "posts"] });
    },
  });

  return (
    <div className="space-y-5">
      <PageHeader
        title="Публикации"
        description="Объявления, события и промо для приложения."
        actions={
          canWrite ? (
            <Button
              type="button"
              className="h-10 w-auto gap-2"
              onClick={openCreate}
            >
              <Plus className="h-4 w-4" aria-hidden />
              Создать
            </Button>
          ) : null
        }
      />

      <Card className="space-y-4 rounded-2xl border-border p-4 shadow-sm">
        <div className="relative">
          <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
          <Input
            value={search}
            onChange={(event) => setSearch(event.target.value)}
            placeholder="Поиск…"
            className="h-11 rounded-xl pl-9"
          />
        </div>

        {posts.isLoading ? <TableSkeleton rows={4} /> : null}
        {posts.isError ? (
          <ErrorState
            message={
              posts.error instanceof Error
                ? posts.error.message
                : "Не удалось загрузить публикации."
            }
            onRetry={() => void posts.refetch()}
          />
        ) : null}
        {!posts.isLoading && !posts.isError && filtered.length === 0 ? (
          <EmptyState
            icon={Megaphone}
            title="Пока нет публикаций"
            description="Создайте объявление, событие или промо — они появятся в приложении."
          />
        ) : null}

        <div className="space-y-3">
          {filtered.map((row) => (
            <div
              key={row.id}
              className="flex flex-col gap-3 rounded-xl border border-border p-4 sm:flex-row sm:items-start sm:justify-between"
            >
              <div className="min-w-0 space-y-1">
                <div className="flex flex-wrap items-center gap-2">
                  <p className="m-0 text-sm font-semibold text-foreground">
                    {row.title}
                  </p>
                  <StatusBadge tone={statusTone(row.status)}>
                    {row.status}
                  </StatusBadge>
                  <span className="text-xs text-muted-foreground">
                    {kindLabel(row.kind)}
                  </span>
                </div>
                <p className="m-0 line-clamp-2 text-sm text-muted-foreground">
                  {row.body || "Без текста"}
                </p>
              </div>
              {canWrite ? (
                <div className="flex flex-wrap gap-2">
                  <Button
                    type="button"
                    variant="outline"
                    className="h-9 w-auto"
                    onClick={() => openEdit(row)}
                  >
                    Изменить
                  </Button>
                  {row.status !== "published" ? (
                    <Button
                      type="button"
                      variant="outline"
                      className="h-9 w-auto"
                      disabled={publish.isPending}
                      onClick={() => publish.mutate(row.id)}
                    >
                      Опубликовать
                    </Button>
                  ) : (
                    <Button
                      type="button"
                      variant="outline"
                      className="h-9 w-auto"
                      disabled={archive.isPending}
                      onClick={() => archive.mutate(row.id)}
                    >
                      В архив
                    </Button>
                  )}
                  <Button
                    type="button"
                    variant="outline"
                    className="h-9 w-auto text-destructive"
                    onClick={() => setDeleteId(row.id)}
                  >
                    Удалить
                  </Button>
                </div>
              ) : null}
            </div>
          ))}
        </div>
      </Card>

      <FormDialog
        open={dialogOpen}
        onClose={() => {
          if (save.isPending) return;
          setDialogOpen(false);
        }}
        title={editing ? "Редактировать публикацию" : "Новая публикация"}
        description="Черновик можно опубликовать позже."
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
              disabled={!form.title.trim() || save.isPending}
              onClick={() => {
                setError("");
                save.mutate();
              }}
            >
              {save.isPending ? "Сохраняем…" : "Сохранить"}
            </Button>
          </>
        }
      >
        <div className="space-y-3">
          <div className="space-y-2">
            <Label htmlFor="post-kind">Тип</Label>
            <select
              id="post-kind"
              className={cn(
                "input h-11 w-full rounded-xl border border-border bg-background px-3 text-sm",
              )}
              value={form.kind}
              onChange={(event) =>
                setForm((prev) => ({
                  ...prev,
                  kind: event.target.value as PostKind,
                }))
              }
            >
              <option value="announcement">Объявление</option>
              <option value="event">Событие</option>
              <option value="promo">Промо</option>
            </select>
          </div>
          <div className="space-y-2">
            <Label htmlFor="post-title">Заголовок</Label>
            <Input
              id="post-title"
              value={form.title}
              onChange={(event) =>
                setForm((prev) => ({ ...prev, title: event.target.value }))
              }
              className="h-11 rounded-xl"
            />
          </div>
          <div className="space-y-2">
            <Label htmlFor="post-body">Текст</Label>
            <textarea
              id="post-body"
              value={form.body}
              onChange={(event) =>
                setForm((prev) => ({ ...prev, body: event.target.value }))
              }
              className="min-h-28 w-full rounded-xl border border-border bg-background px-3 py-2 text-sm"
            />
          </div>
          <div className="space-y-2">
            <Label htmlFor="post-link">Ссылка (необязательно)</Label>
            <Input
              id="post-link"
              value={form.linkUrl}
              onChange={(event) =>
                setForm((prev) => ({ ...prev, linkUrl: event.target.value }))
              }
              className="h-11 rounded-xl"
              placeholder="https://"
            />
          </div>
          {form.kind === "event" ? (
            <>
              <div className="grid gap-3 sm:grid-cols-2">
                <div className="space-y-2">
                  <Label htmlFor="post-starts">Начало</Label>
                  <Input
                    id="post-starts"
                    type="datetime-local"
                    value={form.startsAt}
                    onChange={(event) =>
                      setForm((prev) => ({
                        ...prev,
                        startsAt: event.target.value,
                      }))
                    }
                    className="h-11 rounded-xl"
                  />
                </div>
                <div className="space-y-2">
                  <Label htmlFor="post-ends">Конец</Label>
                  <Input
                    id="post-ends"
                    type="datetime-local"
                    value={form.endsAt}
                    onChange={(event) =>
                      setForm((prev) => ({
                        ...prev,
                        endsAt: event.target.value,
                      }))
                    }
                    className="h-11 rounded-xl"
                  />
                </div>
              </div>
              <div className="space-y-2">
                <Label htmlFor="post-location">Место</Label>
                <Input
                  id="post-location"
                  value={form.locationText}
                  onChange={(event) =>
                    setForm((prev) => ({
                      ...prev,
                      locationText: event.target.value,
                    }))
                  }
                  className="h-11 rounded-xl"
                />
              </div>
            </>
          ) : null}
          <div className="space-y-2">
            <Label htmlFor="post-image">Обложка</Label>
            <Input
              id="post-image"
              type="file"
              accept="image/jpeg,image/png,image/webp"
              className="h-11 rounded-xl"
              onChange={(event) =>
                setImageFile(event.target.files?.[0] ?? null)
              }
            />
          </div>
          {error ? <p className="m-0 text-sm text-destructive">{error}</p> : null}
        </div>
      </FormDialog>

      <ConfirmActionDialog
        open={Boolean(deleteId)}
        onClose={() => setDeleteId(null)}
        title="Удалить публикацию?"
        description="Её больше не увидят в приложении."
        confirmLabel="Удалить"
        busy={remove.isPending}
        destructive
        onConfirm={() => {
          if (deleteId) remove.mutate(deleteId);
        }}
      />
    </div>
  );
}
