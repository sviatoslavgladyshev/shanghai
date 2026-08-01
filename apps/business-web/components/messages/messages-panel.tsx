"use client";

import {
  useEffect,
  useMemo,
  useRef,
  useState,
  type ChangeEvent,
} from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Search, SquarePen } from "lucide-react";
import { useSearchParams } from "next/navigation";
import {
  ConversationList,
  type KindFilter,
} from "@/components/messages/conversation-list";
import { MessageThread } from "@/components/messages/message-thread";
import { PageHeader } from "@/components/shared/page-header";
import { Button, Card, Input } from "@/components/ui";
import {
  apiFetch,
  type Conversation,
  type DirectoryBusiness,
  type Message,
} from "@/lib/api";
import { useBusiness } from "@/lib/business-context";
import { conversationDisplayName } from "@/lib/business-entities";
import { messageTypeFromMime, normalizeChatMime } from "@/lib/chat-mime";
import { useT } from "@/lib/i18n";
import { cn } from "@/lib/utils";

export function MessagesPanel({ enabled }: { enabled: boolean }) {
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
  const [showArchived, setShowArchived] = useState(false);
  const [recording, setRecording] = useState(false);
  const [recordingSeconds, setRecordingSeconds] = useState(0);
  const mediaInputRef = useRef<HTMLInputElement | null>(null);
  const fileInputRef = useRef<HTMLInputElement | null>(null);
  const mediaRecorderRef = useRef<MediaRecorder | null>(null);
  const mediaChunksRef = useRef<Blob[]>([]);
  const recordingTimerRef = useRef<ReturnType<typeof setInterval> | null>(null);

  const apiKind = kind === "UNREAD" ? "ALL" : kind;

  const conversations = useQuery({
    queryKey: ["business", businessId, "conversations", apiKind, showArchived],
    queryFn: () =>
      apiFetch<Conversation[]>(
        `/business/conversations?businessId=${businessId}&kind=${apiKind}&archived=${showArchived}`,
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

  const conversationDetail = useQuery({
    queryKey: ["business", businessId, "conversation", selected],
    queryFn: () =>
      apiFetch<Conversation>(`/business/conversations/${selected}`),
    enabled: enabled && !!selected,
    refetchInterval: enabled && selected ? 2000 : false,
  });

  const peerTyping = Boolean(conversationDetail.data?.peer_typing);
  const typingSignalRef = useRef<{
    debounce?: ReturnType<typeof setTimeout>;
    idle?: ReturnType<typeof setTimeout>;
    refresh?: ReturnType<typeof setInterval>;
    active: boolean;
  }>({ active: false });

  useEffect(() => {
    return () => {
      const state = typingSignalRef.current;
      if (state.debounce) clearTimeout(state.debounce);
      if (state.idle) clearTimeout(state.idle);
      if (state.refresh) clearInterval(state.refresh);
      if (selected && state.active) {
        void apiFetch(`/business/conversations/${selected}/typing`, {
          method: "POST",
          body: JSON.stringify({ typing: false }),
        }).catch(() => undefined);
      }
    };
  }, [selected]);

  function signalTyping(typing: boolean) {
    if (!selected) return;
    typingSignalRef.current.active = typing;
    void apiFetch(`/business/conversations/${selected}/typing`, {
      method: "POST",
      body: JSON.stringify({ typing }),
    }).catch(() => undefined);
  }

  function handleDraftChange(value: string) {
    setDraft(value);
    const state = typingSignalRef.current;
    if (state.debounce) clearTimeout(state.debounce);
    if (state.idle) clearTimeout(state.idle);
    const trimmed = value.trim();
    if (!trimmed || editingId) {
      if (state.refresh) clearInterval(state.refresh);
      signalTyping(false);
      return;
    }
    state.debounce = setTimeout(() => {
      signalTyping(true);
      if (state.refresh) clearInterval(state.refresh);
      state.refresh = setInterval(() => signalTyping(true), 3000);
    }, 400);
    state.idle = setTimeout(() => {
      if (state.refresh) clearInterval(state.refresh);
      signalTyping(false);
    }, 2000);
  }

  const orderedMessages = useMemo(() => {
    return (messages.data ?? [])
      .slice()
      .sort(
        (a, b) =>
          new Date(a.sent_at).getTime() - new Date(b.sent_at).getTime() ||
          a.sequence_number - b.sequence_number,
      );
  }, [messages.data]);

  const send = useMutation({
    mutationFn: async () => {
      if (selected) {
        void apiFetch(`/business/conversations/${selected}/typing`, {
          method: "POST",
          body: JSON.stringify({ typing: false }),
        }).catch(() => undefined);
      }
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
      const mimeType = normalizeChatMime(file);
      const presign = await apiFetch<{
        attachmentId: string;
        uploadUrl: string;
      }>(
        `/business/conversations/${selected}/attachments/presign?businessId=${businessId}`,
        {
          method: "POST",
          body: JSON.stringify({
            fileName: file.name || `file.${mimeType.split("/")[1] || "bin"}`,
            mimeType,
            sizeBytes: file.size,
          }),
        },
      );
      if (!presign.uploadUrl.startsWith("mock://")) {
        const put = await fetch(presign.uploadUrl, {
          method: "PUT",
          headers: { "content-type": mimeType },
          body: file,
        });
        if (!put.ok) throw new Error("Не удалось загрузить файл");
      }
      await apiFetch(
        `/business/conversations/${selected}/messages?businessId=${businessId}`,
        {
          method: "POST",
          body: JSON.stringify({
            body: "",
            clientMessageId: crypto.randomUUID(),
            attachmentIds: [presign.attachmentId],
            messageType: messageTypeFromMime(mimeType),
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

  async function sendLocation() {
    if (!selected || !businessId) return;
    setAttachOpen(false);
    setUploadError("");
    try {
      const position = await new Promise<GeolocationPosition>((resolve, reject) => {
        if (!navigator.geolocation) {
          reject(new Error("Геолокация недоступна в этом браузере"));
          return;
        }
        navigator.geolocation.getCurrentPosition(resolve, reject, {
          enableHighAccuracy: true,
          timeout: 12000,
        });
      });
      await apiFetch(
        `/business/conversations/${selected}/messages?businessId=${businessId}`,
        {
          method: "POST",
          body: JSON.stringify({
            body: JSON.stringify({
              lat: position.coords.latitude,
              lng: position.coords.longitude,
              accuracy: position.coords.accuracy,
              label: "Моя геолокация",
            }),
            clientMessageId: crypto.randomUUID(),
            messageType: "LOCATION",
          }),
        },
      );
      void qc.invalidateQueries({ queryKey: ["messages", selected] });
    } catch (error) {
      setUploadError(
        error instanceof Error ? error.message : "Не удалось отправить геолокацию",
      );
    }
  }

  async function toggleVoiceRecord() {
    if (recording) {
      mediaRecorderRef.current?.stop();
      return;
    }
    try {
      const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      const mimeType = MediaRecorder.isTypeSupported("audio/webm")
        ? "audio/webm"
        : "audio/mp4";
      const recorder = new MediaRecorder(stream, { mimeType });
      mediaChunksRef.current = [];
      recorder.ondataavailable = (event) => {
        if (event.data.size > 0) mediaChunksRef.current.push(event.data);
      };
      recorder.onstop = () => {
        stream.getTracks().forEach((track) => track.stop());
        if (recordingTimerRef.current) clearInterval(recordingTimerRef.current);
        setRecording(false);
        setRecordingSeconds(0);
        const blob = new Blob(mediaChunksRef.current, { type: mimeType });
        const ext = mimeType.includes("webm") ? "webm" : "m4a";
        const file = new File([blob], `voice-${Date.now()}.${ext}`, {
          type: mimeType,
        });
        void uploadAttachment(file);
      };
      mediaRecorderRef.current = recorder;
      recorder.start();
      setRecording(true);
      setRecordingSeconds(0);
      recordingTimerRef.current = setInterval(() => {
        setRecordingSeconds((value) => value + 1);
      }, 1000);
    } catch (error) {
      setUploadError(
        error instanceof Error ? error.message : "Не удалось начать запись",
      );
    }
  }

  async function mutateInbox(
    conversationId: string,
    action: "pin" | "unpin" | "archive" | "unarchive" | "hide",
  ) {
    if (!businessId) return;
    const method = action === "unpin" ? "DELETE" : "POST";
    const path =
      action === "unpin" || action === "pin"
        ? `/business/conversations/${conversationId}/pin?businessId=${businessId}`
        : action === "archive"
          ? `/business/conversations/${conversationId}/archive?businessId=${businessId}`
          : action === "unarchive"
            ? `/business/conversations/${conversationId}/unarchive?businessId=${businessId}`
            : `/business/conversations/${conversationId}/hide?businessId=${businessId}`;
    await apiFetch(path, { method });
    if (action === "hide" && selected === conversationId) {
      setSelected(undefined);
      setMobileShowThread(false);
    }
    void qc.invalidateQueries({
      queryKey: ["business", businessId, "conversations"],
    });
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
            <SquarePen className="h-4 w-4" aria-hidden />
            {t("pages.messages.new")}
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
        <ConversationList
          list={list}
          selectedId={selected}
          kind={kind}
          listSearch={listSearch}
          isLoading={conversations.isLoading}
          isError={conversations.isError}
          errorMessage={
            conversations.error instanceof Error
              ? conversations.error.message
              : undefined
          }
          mobileShowThread={mobileShowThread}
          showArchived={showArchived}
          onKindChange={setKind}
          onSearchChange={setListSearch}
          onShowArchivedChange={setShowArchived}
          onSelect={(id) => {
            setSelected(id);
            setMobileShowThread(true);
          }}
          onPin={(id, pinned) =>
            void mutateInbox(id, pinned ? "unpin" : "pin")
          }
          onArchive={(id) =>
            void mutateInbox(id, showArchived ? "unarchive" : "archive")
          }
          onHide={(id) => {
            if (window.confirm("Удалить диалог из списка? Собеседник его сохранит.")) {
              void mutateInbox(id, "hide");
            }
          }}
          onRetry={() => void conversations.refetch()}
        />

        <MessageThread
          conversation={selectedConversation}
          displayName={displayName}
          businessId={businessId}
          orderedMessages={orderedMessages}
          messagesLoading={messages.isLoading}
          messagesError={messages.isError}
          messagesErrorMessage={
            messages.error instanceof Error
              ? messages.error.message
              : undefined
          }
          onRetryMessages={() => void messages.refetch()}
          draft={draft}
          editingId={editingId}
          uploading={uploading}
          uploadError={uploadError}
          attachOpen={attachOpen}
          sendPending={send.isPending}
          peerTyping={peerTyping}
          recording={recording}
          recordingSeconds={recordingSeconds}
          mobileShowThread={mobileShowThread}
          onBack={() => setMobileShowThread(false)}
          onDraftChange={handleDraftChange}
          onCancelEdit={() => {
            setEditingId(undefined);
            setDraft("");
          }}
          onSend={() => send.mutate()}
          onEditMessage={(message) => {
            setEditingId(message.id);
            setDraft(message.body || "");
          }}
          onDeleteMessage={(messageId) => {
            void apiFetch(
              `/business/conversations/${selected}/messages/${messageId}`,
              { method: "DELETE" },
            ).then(() =>
              qc.invalidateQueries({
                queryKey: ["messages", selected],
              }),
            );
          }}
          onAttachOpenChange={setAttachOpen}
          onFileChange={onFileChange}
          onPickLocation={() => void sendLocation()}
          onToggleVoiceRecord={() => void toggleVoiceRecord()}
          mediaInputRef={mediaInputRef}
          fileInputRef={fileInputRef}
        />
      </Card>
    </div>
  );
}
