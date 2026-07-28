"use client";

import {
  useEffect,
  useMemo,
  useRef,
  useState,
  type ChangeEvent,
} from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { format, isSameDay } from "date-fns";
import {
  Building2,
  FileText,
  Image as ImageIcon,
  Loader2,
  Lock,
  MessageSquare,
  Mic,
  Plus,
  Search,
  Send,
  Video,
} from "lucide-react";
import { useSearchParams } from "next/navigation";
import { PageHeader } from "@/components/shared/page-header";
import {
  EmptyState,
  ErrorState,
  InitialsAvatar,
  ListSkeleton,
  SegmentedControl,
  StatusBadge,
} from "@/components/shared/empty-state";
import { Button, Card, Input } from "@/components/ui";
import { PeerSocialPanel } from "@/components/peer-social-panel";
import {
  apiFetch,
  type Conversation,
  type DirectoryBusiness,
  type Message,
} from "@/lib/api";
import { useBusiness } from "@/lib/business-context";
import { conversationDisplayName } from "@/lib/business-entities";
import { formatListTime } from "@/lib/format-relative";
import { dateFnsLocale, useLocale, useT } from "@/lib/i18n";
import { cn } from "@/lib/utils";

type KindFilter = "ALL" | "CUSTOMER" | "B2B" | "UNREAD";

function MessageBubble({
  message,
  mine,
  onEdit,
  onDelete,
}: {
  message: Message;
  mine: boolean;
  onEdit: () => void;
  onDelete: () => void;
}) {
  const deleted = Boolean(message.deleted || message.deleted_at);
  let location: { lat?: number; lng?: number; label?: string } | null = null;
  if (!deleted && message.message_type === "LOCATION") {
    try {
      location = JSON.parse(message.body || "{}") as {
        lat?: number;
        lng?: number;
        label?: string;
      };
    } catch {
      location = null;
    }
  }

  return (
    <article
      className={cn(
        "group max-w-[85%] rounded-2xl px-3.5 py-2.5 text-sm shadow-sm sm:max-w-[70%]",
        mine
          ? "ml-auto rounded-br-md bg-primary text-primary-foreground"
          : "mr-auto rounded-bl-md border border-border bg-card text-foreground",
      )}
      onDoubleClick={() => {
        if (mine && !deleted) onEdit();
      }}
    >
      {deleted ? (
        <p className="m-0 italic opacity-80">Сообщение удалено</p>
      ) : null}
      {!deleted && location ? (
        <p className="m-0">
          <span className="font-medium">{location.label || "Геолокация"}</span>
          {location.lng != null && location.lat != null ? (
            <>
              <br />
              <a
                className={cn(
                  "underline underline-offset-2",
                  mine ? "text-primary-foreground" : "text-foreground",
                )}
                href={`https://uri.amap.com/marker?position=${location.lng},${location.lat}`}
                target="_blank"
                rel="noreferrer"
              >
                Открыть на карте
              </a>
            </>
          ) : null}
        </p>
      ) : null}
      {!deleted && !location && message.body ? (
        <p className="m-0 whitespace-pre-wrap break-words">{message.body}</p>
      ) : null}
      {!deleted
        ? (message.attachments ?? []).map((attachment) => {
            if (
              attachment.mime_type.startsWith("image/") &&
              attachment.download_url
            ) {
              return (
                // eslint-disable-next-line @next/next/no-img-element
                <img
                  key={attachment.id}
                  src={attachment.download_url}
                  alt={attachment.file_name}
                  className="mt-2 max-h-48 rounded-lg"
                />
              );
            }
            if (
              attachment.mime_type.startsWith("video/") &&
              attachment.download_url
            ) {
              return (
                <video
                  key={attachment.id}
                  src={attachment.download_url}
                  controls
                  className="mt-2 max-h-48 rounded-lg"
                />
              );
            }
            return (
              <a
                key={attachment.id}
                href={attachment.download_url}
                target="_blank"
                rel="noreferrer"
                className={cn(
                  "mt-2 inline-flex items-center gap-1.5 underline underline-offset-2",
                  mine ? "text-primary-foreground" : "text-foreground",
                )}
              >
                {attachment.mime_type.startsWith("audio/")
                  ? "Голосовое"
                  : attachment.file_name}
              </a>
            );
          })
        : null}
      <div
        className={cn(
          "mt-1.5 flex items-center gap-2 text-[11px]",
          mine ? "text-primary-foreground/80" : "text-muted-foreground",
        )}
      >
        <span>{format(new Date(message.sent_at), "HH:mm")}</span>
        {message.edited_at && !deleted ? <span>изменено</span> : null}
        {message.encrypted ? (
          <Lock className="h-3 w-3" aria-label="Зашифровано" />
        ) : null}
      </div>
      {mine && !deleted ? (
        <div className="mt-1.5 hidden gap-2 group-hover:flex">
          <button
            type="button"
            className="text-[11px] underline underline-offset-2 opacity-90"
            onClick={onEdit}
          >
            Править
          </button>
          <button
            type="button"
            className="text-[11px] underline underline-offset-2 opacity-90"
            onClick={onDelete}
          >
            Удалить
          </button>
        </div>
      ) : null}
    </article>
  );
}

export function MessagesPanel({ enabled }: { enabled: boolean }) {
  const { locale } = useLocale();
  const t = useT();
  const businessId = useBusiness().activeBusinessId;
  const qc = useQueryClient();
  const searchParams = useSearchParams();
  const focusConversationId = searchParams.get("conversationId") ?? undefined;

  const [selected, setSelected] = useState<string>();
  const [draft, setDraft] = useState("");
  const [kind, setKind] = useState<KindFilter>("ALL");
  const [listSearch, setListSearch] = useState("");
  const [composeOpen, setComposeOpen] = useState(false);
  const [directorySearch, setDirectorySearch] = useState("");
  const [peerId, setPeerId] = useState("");
  const [firstMessage, setFirstMessage] = useState("");
  const [editingId, setEditingId] = useState<string>();
  const [uploading, setUploading] = useState(false);
  const [uploadError, setUploadError] = useState("");
  const [attachOpen, setAttachOpen] = useState(false);
  const [mobileShowThread, setMobileShowThread] = useState(false);
  const threadEndRef = useRef<HTMLDivElement | null>(null);
  const mediaInputRef = useRef<HTMLInputElement | null>(null);
  const fileInputRef = useRef<HTMLInputElement | null>(null);
  const audioInputRef = useRef<HTMLInputElement | null>(null);

  const apiKind = kind === "UNREAD" ? "ALL" : kind;

  const conversations = useQuery({
    queryKey: ["business", businessId, "conversations", apiKind],
    queryFn: () =>
      apiFetch<Conversation[]>(
        `/business/conversations?businessId=${businessId}&kind=${apiKind}`,
      ),
    enabled: enabled && !!businessId,
    refetchInterval: enabled && businessId ? 4000 : false,
  });

  const directory = useQuery({
    queryKey: ["business", businessId, "directory", directorySearch],
    queryFn: () =>
      apiFetch<DirectoryBusiness[]>(
        `/business/directory?businessId=${businessId}&search=${encodeURIComponent(directorySearch)}`,
      ),
    enabled: enabled && !!businessId && composeOpen,
  });

  const list = useMemo(() => {
    const rows = conversations.data ?? [];
    const needle = listSearch.trim().toLowerCase();
    return rows.filter((conversation) => {
      if (kind === "UNREAD" && Number(conversation.unread_count) <= 0) {
        return false;
      }
      if (!needle) return true;
      const name = conversationDisplayName(conversation).toLowerCase();
      const preview = (conversation.last_message ?? "").toLowerCase();
      return name.includes(needle) || preview.includes(needle);
    });
  }, [conversations.data, kind, listSearch]);

  useEffect(() => {
    if (focusConversationId) {
      setSelected(focusConversationId);
      setMobileShowThread(true);
    }
  }, [focusConversationId]);

  useEffect(() => {
    if (!list.length) {
      if (!focusConversationId) setSelected(undefined);
      return;
    }
    if (!selected || !list.some((row) => row.id === selected)) {
      if (focusConversationId && list.some((row) => row.id === focusConversationId)) {
        setSelected(focusConversationId);
        return;
      }
      if (!focusConversationId) setSelected(list[0].id);
    }
  }, [list, selected, focusConversationId]);

  useEffect(() => {
    if (!enabled || !selected || !businessId) return;
    void apiFetch(`/business/conversations/${selected}/read?businessId=${businessId}`, {
      method: "POST",
      body: JSON.stringify({ businessId }),
    })
      .then(() => {
        void qc.invalidateQueries({
          queryKey: ["business", businessId, "conversations"],
        });
      })
      .catch(() => undefined);
  }, [enabled, selected, businessId, qc]);

  const messages = useQuery({
    queryKey: ["messages", selected],
    queryFn: () =>
      apiFetch<Message[]>(`/business/conversations/${selected}/messages`),
    enabled: enabled && !!selected,
    refetchInterval: enabled ? 2500 : false,
  });

  const orderedMessages = useMemo(() => {
    return (messages.data ?? [])
      .slice()
      .sort(
        (a, b) =>
          new Date(a.sent_at).getTime() - new Date(b.sent_at).getTime() ||
          a.sequence_number - b.sequence_number,
      );
  }, [messages.data]);

  useEffect(() => {
    threadEndRef.current?.scrollIntoView({ behavior: "smooth" });
  }, [orderedMessages.length, selected]);

  const send = useMutation({
    mutationFn: async () => {
      if (editingId) {
        return apiFetch(
          `/business/conversations/${selected}/messages/${editingId}`,
          {
            method: "PATCH",
            body: JSON.stringify({ body: draft }),
          },
        );
      }
      return apiFetch(
        `/business/conversations/${selected}/messages?businessId=${businessId}`,
        {
          method: "POST",
          body: JSON.stringify({
            body: draft,
            clientMessageId: crypto.randomUUID(),
          }),
        },
      );
    },
    onSuccess: () => {
      setDraft("");
      setEditingId(undefined);
      void qc.invalidateQueries({ queryKey: ["messages", selected] });
      void qc.invalidateQueries({
        queryKey: ["business", businessId, "conversations"],
      });
    },
  });

  const startB2b = useMutation({
    mutationFn: () =>
      apiFetch<Conversation>(`/business/conversations`, {
        method: "POST",
        body: JSON.stringify({
          businessId,
          peerBusinessId: peerId,
          message: firstMessage,
          clientMessageId: crypto.randomUUID(),
          category: "SUPPLIER",
          subject: "B2B",
        }),
      }),
    onSuccess: (row) => {
      setComposeOpen(false);
      setFirstMessage("");
      setPeerId("");
      setDirectorySearch("");
      setKind("B2B");
      setSelected(row.id);
      setMobileShowThread(true);
      void qc.invalidateQueries({
        queryKey: ["business", businessId, "conversations"],
      });
    },
  });

  async function uploadAttachment(file: File) {
    if (!selected || !businessId) return;
    setUploading(true);
    setUploadError("");
    setAttachOpen(false);
    try {
      const mimeType = file.type || "application/pdf";
      const presign = await apiFetch<{
        attachmentId: string;
        uploadUrl: string;
      }>(
        `/business/conversations/${selected}/attachments/presign?businessId=${businessId}`,
        {
          method: "POST",
          body: JSON.stringify({
            fileName: file.name,
            mimeType,
            sizeBytes: file.size,
          }),
        },
      );
      const put = await fetch(presign.uploadUrl, {
        method: "PUT",
        headers: { "content-type": mimeType },
        body: file,
      });
      if (!put.ok) throw new Error("Не удалось загрузить файл");
      const messageType = mimeType.startsWith("image/")
        ? "IMAGE"
        : mimeType.startsWith("video/")
          ? "VIDEO"
          : mimeType.startsWith("audio/")
            ? "VOICE"
            : "FILE";
      await apiFetch(
        `/business/conversations/${selected}/messages?businessId=${businessId}`,
        {
          method: "POST",
          body: JSON.stringify({
            body: "",
            clientMessageId: crypto.randomUUID(),
            attachmentIds: [presign.attachmentId],
            messageType,
          }),
        },
      );
      void qc.invalidateQueries({ queryKey: ["messages", selected] });
      void qc.invalidateQueries({
        queryKey: ["business", businessId, "conversations"],
      });
    } catch (error) {
      setUploadError(
        error instanceof Error ? error.message : "Ошибка загрузки вложения",
      );
    } finally {
      setUploading(false);
    }
  }

  function onFileChange(event: ChangeEvent<HTMLInputElement>) {
    const file = event.target.files?.[0];
    if (file) void uploadAttachment(file);
    event.currentTarget.value = "";
  }

  const selectedConversation = (conversations.data ?? []).find(
    (row) => row.id === selected,
  );
  const displayName = selectedConversation
    ? conversationDisplayName(selectedConversation)
    : "";

  return (
    <div className="flex min-h-0 flex-col gap-4">
      <PageHeader
        title={t("pages.messages.title")}
        description={t("pages.messages.subtitle")}
        actions={
          <Button
            type="button"
            className="h-10 w-auto"
            onClick={() => setComposeOpen((value) => !value)}
          >
            Новое сообщение
          </Button>
        }
      />

      {composeOpen ? (
        <Card className="rounded-2xl border-border p-4 shadow-sm">
          <h2 className="m-0 text-base font-semibold text-foreground">
            Новый чат с бизнесом
          </h2>
          <p className="mt-1 text-sm text-muted-foreground">
            Для поставщиков, партнёров и других организаций на Ateno.
          </p>
          <div className="relative mt-3 max-w-md">
            <Search
              className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground"
              aria-hidden
            />
            <Input
              value={directorySearch}
              onChange={(event) => setDirectorySearch(event.target.value)}
              placeholder="Поиск бизнеса…"
              className="h-11 rounded-xl pl-9"
            />
          </div>
          <div className="mt-3 max-h-48 space-y-1 overflow-y-auto">
            {(directory.data ?? []).map((business) => (
              <button
                key={business.id}
                type="button"
                className={cn(
                  "flex w-full items-center justify-between rounded-xl border px-3 py-2.5 text-left text-sm transition-colors",
                  peerId === business.id
                    ? "border-border bg-muted"
                    : "border-transparent hover:bg-muted/60",
                )}
                onClick={() => setPeerId(business.id)}
              >
                <span className="min-w-0">
                  <span className="block font-medium text-foreground">
                    {business.name}
                  </span>
                  <span className="block text-xs text-muted-foreground">
                    {[business.category, business.city]
                      .filter(Boolean)
                      .join(" · ") || "Бизнес"}
                  </span>
                </span>
                <span className="text-xs text-muted-foreground">
                  {peerId === business.id ? "Выбран" : "Выбрать"}
                </span>
              </button>
            ))}
            {!directory.isLoading && (directory.data ?? []).length === 0 ? (
              <p className="px-1 text-sm text-muted-foreground">
                Ничего не найдено
              </p>
            ) : null}
          </div>
          <textarea
            className="mt-3 min-h-[88px] w-full rounded-xl border border-border bg-background px-3 py-2.5 text-sm outline-none focus-visible:ring-2 focus-visible:ring-ring/20"
            value={firstMessage}
            onChange={(event) => setFirstMessage(event.target.value)}
            placeholder="Первое сообщение…"
          />
          <div className="mt-3 flex flex-wrap gap-2">
            <Button
              type="button"
              className="h-10 w-auto"
              disabled={
                !peerId || !firstMessage.trim() || startB2b.isPending
              }
              onClick={() => startB2b.mutate()}
            >
              {startB2b.isPending ? "Отправка…" : "Начать переписку"}
            </Button>
            <Button
              type="button"
              variant="outline"
              className="h-10 w-auto"
              onClick={() => setComposeOpen(false)}
            >
              Отмена
            </Button>
          </div>
          {startB2b.error ? (
            <p className="mt-2 text-sm text-destructive">
              {(startB2b.error as Error).message}
            </p>
          ) : null}
        </Card>
      ) : null}

      <Card className="flex min-h-[560px] flex-1 overflow-hidden rounded-2xl border-border shadow-sm lg:min-h-[calc(100svh-13rem)]">
        <div
          className={cn(
            "flex w-full flex-col border-border lg:w-[320px] lg:shrink-0 lg:border-r xl:w-[360px]",
            mobileShowThread ? "hidden lg:flex" : "flex",
          )}
        >
          <div className="space-y-3 border-b border-border p-3">
            <div className="relative">
              <Search
                className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground"
                aria-hidden
              />
              <Input
                value={listSearch}
                onChange={(event) => setListSearch(event.target.value)}
                placeholder="Поиск по сообщениям"
                className="h-10 rounded-xl pl-9"
                aria-label="Поиск по сообщениям"
              />
            </div>
            <SegmentedControl
              value={kind}
              onChange={setKind}
              className="w-full overflow-x-auto"
              options={[
                { id: "ALL", label: "Все" },
                { id: "CUSTOMER", label: "Клиенты" },
                { id: "B2B", label: "Бизнесы" },
                { id: "UNREAD", label: "Непрочит." },
              ]}
            />
          </div>

          <div className="min-h-0 flex-1 overflow-y-auto">
            {conversations.isLoading ? <ListSkeleton rows={6} /> : null}
            {conversations.isError ? (
              <div className="p-3">
                <ErrorState
                  message={
                    conversations.error instanceof Error
                      ? conversations.error.message
                      : "Не удалось загрузить диалоги."
                  }
                  onRetry={() => void conversations.refetch()}
                />
              </div>
            ) : null}
            {!conversations.isLoading &&
            !conversations.isError &&
            list.length === 0 ? (
              <EmptyState
                icon={MessageSquare}
                title="Диалогов пока нет"
                description="Новые переписки с клиентами и партнёрами появятся здесь."
                className="py-10"
              />
            ) : null}
            {list.map((conversation) => {
              const name = conversationDisplayName(conversation);
              const unread = Number(conversation.unread_count) > 0;
              const active = selected === conversation.id;
              return (
                <button
                  key={conversation.id}
                  type="button"
                  className={cn(
                    "flex w-full items-start gap-3 border-b border-border px-3 py-3 text-left transition-colors",
                    active ? "bg-muted" : "hover:bg-muted/50",
                    unread && !active ? "bg-muted/30" : null,
                  )}
                  onClick={() => {
                    setSelected(conversation.id);
                    setMobileShowThread(true);
                  }}
                >
                  <div className="relative">
                    <InitialsAvatar name={name} size="sm" />
                    {conversation.peer_online ? (
                      <span className="absolute -bottom-0.5 -right-0.5 h-2.5 w-2.5 rounded-full border-2 border-card bg-emerald-500" />
                    ) : null}
                  </div>
                  <span className="min-w-0 flex-1">
                    <span className="flex items-center justify-between gap-2">
                      <span
                        className={cn(
                          "truncate text-sm text-foreground",
                          unread ? "font-semibold" : "font-medium",
                        )}
                      >
                        {name}
                      </span>
                      <span className="shrink-0 text-[11px] text-muted-foreground">
                        {formatListTime(conversation.last_message_at, locale)}
                      </span>
                    </span>
                    <span className="mt-0.5 flex items-center gap-2">
                      <span className="truncate text-xs text-muted-foreground">
                        {conversation.last_message ||
                          (conversation.kind === "B2B"
                            ? "Бизнес-переписка"
                            : "Клиентский диалог")}
                      </span>
                      {unread ? (
                        <span className="inline-flex h-5 min-w-5 shrink-0 items-center justify-center rounded-full bg-primary px-1.5 text-[10px] font-semibold text-primary-foreground">
                          {conversation.unread_count}
                        </span>
                      ) : null}
                    </span>
                    <span className="mt-1 inline-flex items-center gap-1 text-[11px] text-muted-foreground">
                      {conversation.kind === "B2B" ? (
                        <Building2 className="h-3 w-3" aria-hidden />
                      ) : null}
                      {conversation.kind === "B2B" ? "Бизнес" : "Клиент"}
                    </span>
                  </span>
                </button>
              );
            })}
          </div>
        </div>

        <div
          className={cn(
            "min-w-0 flex-1 flex-col",
            mobileShowThread ? "flex" : "hidden lg:flex",
          )}
        >
          {!selectedConversation ? (
            <div className="flex flex-1 items-center justify-center p-6">
              <EmptyState
                icon={MessageSquare}
                title="Выберите диалог"
                description="Откройте переписку слева, чтобы ответить клиенту или партнёру."
              />
            </div>
          ) : (
            <>
              <div className="flex items-start justify-between gap-3 border-b border-border px-4 py-3">
                <div className="flex min-w-0 items-start gap-3">
                  <Button
                    type="button"
                    variant="ghost"
                    size="sm"
                    className="h-9 w-auto lg:hidden"
                    onClick={() => setMobileShowThread(false)}
                  >
                    Назад
                  </Button>
                  <InitialsAvatar name={displayName} size="sm" />
                  <div className="min-w-0">
                    <p className="m-0 truncate text-sm font-semibold text-foreground">
                      {displayName}
                    </p>
                    <p className="m-0 mt-0.5 truncate text-xs text-muted-foreground">
                      {selectedConversation.peer_online
                        ? "в сети"
                        : selectedConversation.peer_last_seen_at
                          ? `был(а) ${format(new Date(selectedConversation.peer_last_seen_at), "d MMM, HH:mm", { locale: dateFnsLocale(locale) })}`
                          : "не в сети"}
                      {" · "}
                      {selectedConversation.kind === "B2B"
                        ? "Бизнес"
                        : "Клиент"}
                    </p>
                  </div>
                </div>
                <span
                  className="inline-flex items-center gap-1 rounded-md border border-border px-2 py-1 text-[11px] text-muted-foreground"
                  title="Сообщения передаются по защищённому соединению"
                >
                  <Lock className="h-3 w-3" aria-hidden />
                  <span className="sr-only sm:not-sr-only">Защищено</span>
                </span>
              </div>

              {selectedConversation.kind === "B2B" &&
              businessId &&
              selectedConversation.counterpart_business_id ? (
                <div className="border-b border-border px-4 py-2">
                  <PeerSocialPanel
                    businessId={businessId}
                    subjectBusinessId={
                      selectedConversation.counterpart_business_id
                    }
                    subjectName={displayName}
                  />
                </div>
              ) : null}

              <div className="flex min-h-0 flex-1 flex-col justify-end overflow-y-auto bg-muted/20 px-4 py-4">
                {messages.isLoading ? (
                  <ListSkeleton rows={4} className="px-0" />
                ) : null}
                {messages.isError ? (
                  <ErrorState
                    message={
                      messages.error instanceof Error
                        ? messages.error.message
                        : "Не удалось загрузить сообщения."
                    }
                    onRetry={() => void messages.refetch()}
                  />
                ) : null}
                {!messages.isLoading && orderedMessages.length === 0 ? (
                  <p className="mb-4 text-center text-sm text-muted-foreground">
                    Напишите первое сообщение в этом диалоге.
                  </p>
                ) : null}
                <div className="space-y-3">
                  {orderedMessages.map((message, index) => {
                    const prev = orderedMessages[index - 1];
                    const showDate =
                      !prev ||
                      !isSameDay(
                        new Date(prev.sent_at),
                        new Date(message.sent_at),
                      );
                    const mine =
                      selectedConversation.kind === "B2B"
                        ? message.sender_business_id === businessId
                        : message.sender_role === "BUSINESS";
                    return (
                      <div key={message.id}>
                        {showDate ? (
                          <div className="mb-3 flex justify-center">
                            <StatusBadge>
                              {format(new Date(message.sent_at), "d MMMM yyyy", {
                                locale: dateFnsLocale(locale),
                              })}
                            </StatusBadge>
                          </div>
                        ) : null}
                        <MessageBubble
                          message={message}
                          mine={mine}
                          onEdit={() => {
                            setEditingId(message.id);
                            setDraft(message.body || "");
                          }}
                          onDelete={() => {
                            void apiFetch(
                              `/business/conversations/${selected}/messages/${message.id}`,
                              { method: "DELETE" },
                            ).then(() =>
                              qc.invalidateQueries({
                                queryKey: ["messages", selected],
                              }),
                            );
                          }}
                        />
                      </div>
                    );
                  })}
                  <div ref={threadEndRef} />
                </div>
              </div>

              <div className="border-t border-border p-3">
                {editingId ? (
                  <div className="mb-2 flex items-center justify-between gap-2 text-xs text-muted-foreground">
                    <span>Редактирование сообщения</span>
                    <button
                      type="button"
                      className="underline underline-offset-2"
                      onClick={() => {
                        setEditingId(undefined);
                        setDraft("");
                      }}
                    >
                      Отменить
                    </button>
                  </div>
                ) : null}
                {uploadError ? (
                  <p className="mb-2 text-xs text-destructive">{uploadError}</p>
                ) : null}
                {uploading ? (
                  <p className="mb-2 flex items-center gap-1.5 text-xs text-muted-foreground">
                    <Loader2 className="h-3.5 w-3.5 animate-spin" aria-hidden />
                    Загрузка вложения…
                  </p>
                ) : null}
                <div className="flex items-end gap-2">
                  <div className="relative">
                    <Button
                      type="button"
                      variant="outline"
                      size="icon"
                      className="h-11 w-11"
                      disabled={!selected || uploading}
                      aria-label="Добавить вложение"
                      onClick={() => setAttachOpen((value) => !value)}
                    >
                      <Plus className="h-4 w-4" />
                    </Button>
                    {attachOpen ? (
                      <div className="absolute bottom-full left-0 z-20 mb-2 w-44 overflow-hidden rounded-xl border border-border bg-card p-1 shadow-lg">
                        <button
                          type="button"
                          className="flex w-full items-center gap-2 rounded-lg px-2.5 py-2 text-sm hover:bg-muted"
                          onClick={() => mediaInputRef.current?.click()}
                        >
                          <ImageIcon className="h-4 w-4" aria-hidden />
                          Фото
                        </button>
                        <button
                          type="button"
                          className="flex w-full items-center gap-2 rounded-lg px-2.5 py-2 text-sm hover:bg-muted"
                          onClick={() => mediaInputRef.current?.click()}
                        >
                          <Video className="h-4 w-4" aria-hidden />
                          Видео
                        </button>
                        <button
                          type="button"
                          className="flex w-full items-center gap-2 rounded-lg px-2.5 py-2 text-sm hover:bg-muted"
                          onClick={() => fileInputRef.current?.click()}
                        >
                          <FileText className="h-4 w-4" aria-hidden />
                          Файл
                        </button>
                        <button
                          type="button"
                          className="flex w-full items-center gap-2 rounded-lg px-2.5 py-2 text-sm hover:bg-muted"
                          onClick={() => audioInputRef.current?.click()}
                        >
                          <Mic className="h-4 w-4" aria-hidden />
                          Голос
                        </button>
                      </div>
                    ) : null}
                  </div>
                  <textarea
                    value={draft}
                    onChange={(event) => setDraft(event.target.value)}
                    rows={1}
                    placeholder={
                      editingId
                        ? "Изменить сообщение…"
                        : selectedConversation.kind === "B2B"
                          ? "Сообщение бизнесу…"
                          : "Ответ клиенту…"
                    }
                    className="max-h-36 min-h-11 flex-1 resize-y rounded-xl border border-border bg-background px-3 py-2.5 text-sm outline-none focus-visible:ring-2 focus-visible:ring-ring/20"
                    onKeyDown={(event) => {
                      if (event.key === "Enter" && !event.shiftKey) {
                        event.preventDefault();
                        if (draft.trim() && !send.isPending) send.mutate();
                      }
                    }}
                  />
                  <Button
                    type="button"
                    className="h-11 w-auto px-4"
                    disabled={
                      (!draft.trim() && !editingId) ||
                      send.isPending ||
                      !selected
                    }
                    onClick={() => send.mutate()}
                  >
                    <Send className="h-4 w-4" aria-hidden />
                    {editingId ? "Сохранить" : "Отправить"}
                  </Button>
                </div>
                <input
                  ref={mediaInputRef}
                  hidden
                  type="file"
                  accept="image/*,video/*"
                  onChange={onFileChange}
                />
                <input
                  ref={fileInputRef}
                  hidden
                  type="file"
                  accept="application/pdf"
                  onChange={onFileChange}
                />
                <input
                  ref={audioInputRef}
                  hidden
                  type="file"
                  accept="audio/*"
                  onChange={onFileChange}
                />
              </div>
            </>
          )}
        </div>
      </Card>
    </div>
  );
}
