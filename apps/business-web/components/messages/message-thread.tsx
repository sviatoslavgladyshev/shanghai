"use client";

import {
  useEffect,
  useRef,
  type ChangeEvent,
  type RefObject,
} from "react";
import { format, isSameDay } from "date-fns";
import {
  FileText,
  Image as ImageIcon,
  Loader2,
  Lock,
  MapPin,
  MessageSquare,
  Mic,
  Plus,
  Send,
  Square,
} from "lucide-react";
import { MessageBubble } from "@/components/messages/message-bubble";
import { PeerSocialPanel } from "@/components/peer-social-panel";
import {
  EmptyState,
  ErrorState,
  InitialsAvatar,
  ListSkeleton,
  StatusBadge,
} from "@/components/shared/empty-state";
import { Button } from "@/components/ui";
import type { Conversation, Message } from "@/lib/api";
import { dateFnsLocale, useLocale } from "@/lib/i18n";
import { cn } from "@/lib/utils";

export function MessageThread({
  conversation,
  displayName,
  businessId,
  orderedMessages,
  messagesLoading,
  messagesError,
  messagesErrorMessage,
  onRetryMessages,
  draft,
  editingId,
  uploading,
  uploadError,
  attachOpen,
  sendPending,
  peerTyping = false,
  recording = false,
  recordingSeconds = 0,
  mobileShowThread,
  onBack,
  onDraftChange,
  onCancelEdit,
  onSend,
  onEditMessage,
  onDeleteMessage,
  onAttachOpenChange,
  onFileChange,
  onPickLocation,
  onToggleVoiceRecord,
  mediaInputRef,
  fileInputRef,
}: {
  conversation?: Conversation;
  displayName: string;
  businessId?: string;
  orderedMessages: Message[];
  messagesLoading: boolean;
  messagesError: boolean;
  messagesErrorMessage?: string;
  onRetryMessages: () => void;
  draft: string;
  editingId?: string;
  uploading: boolean;
  uploadError: string;
  attachOpen: boolean;
  sendPending: boolean;
  peerTyping?: boolean;
  recording?: boolean;
  recordingSeconds?: number;
  mobileShowThread: boolean;
  onBack: () => void;
  onDraftChange: (value: string) => void;
  onCancelEdit: () => void;
  onSend: () => void;
  onEditMessage: (message: Message) => void;
  onDeleteMessage: (messageId: string) => void;
  onAttachOpenChange: (open: boolean) => void;
  onFileChange: (event: ChangeEvent<HTMLInputElement>) => void;
  onPickLocation: () => void;
  onToggleVoiceRecord: () => void;
  mediaInputRef: RefObject<HTMLInputElement | null>;
  fileInputRef: RefObject<HTMLInputElement | null>;
}) {
  const { locale } = useLocale();
  const threadEndRef = useRef<HTMLDivElement | null>(null);
  const selected = conversation?.id;

  useEffect(() => {
    threadEndRef.current?.scrollIntoView({ behavior: "smooth" });
  }, [orderedMessages.length, selected, peerTyping]);

  return (
    <div
      className={cn(
        "min-w-0 flex-1 flex-col",
        mobileShowThread ? "flex" : "hidden lg:flex",
      )}
    >
      {!conversation ? (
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
                onClick={onBack}
              >
                Назад
              </Button>
              <InitialsAvatar name={displayName} size="sm" />
              <div className="min-w-0">
                <p className="m-0 truncate text-sm font-semibold text-foreground">
                  {displayName}
                </p>
                <p className="m-0 mt-0.5 truncate text-xs text-muted-foreground">
                  {peerTyping
                    ? "печатает…"
                    : conversation.peer_online
                      ? "в сети"
                      : conversation.peer_last_seen_at
                        ? `был(а) ${format(new Date(conversation.peer_last_seen_at), "d MMM, HH:mm", { locale: dateFnsLocale(locale) })}`
                        : "не в сети"}
                  {" · "}
                  {conversation.kind === "B2B" ? "Бизнес" : "Клиент"}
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

          {conversation.kind === "B2B" &&
          businessId &&
          conversation.counterpart_business_id ? (
            <div className="border-b border-border px-4 py-2">
              <PeerSocialPanel
                businessId={businessId}
                subjectBusinessId={conversation.counterpart_business_id}
                subjectName={displayName}
              />
            </div>
          ) : null}

          <div className="flex min-h-0 flex-1 flex-col justify-end overflow-y-auto bg-muted/20 px-4 py-4">
            {messagesLoading ? (
              <ListSkeleton rows={4} className="px-0" />
            ) : null}
            {messagesError ? (
              <ErrorState
                message={
                  messagesErrorMessage || "Не удалось загрузить сообщения."
                }
                onRetry={onRetryMessages}
              />
            ) : null}
            {!messagesLoading && orderedMessages.length === 0 ? (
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
                  conversation.kind === "B2B"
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
                      onEdit={() => onEditMessage(message)}
                      onDelete={() => onDeleteMessage(message.id)}
                    />
                  </div>
                );
              })}
              {peerTyping ? (
                <div className="mr-auto w-fit rounded-2xl rounded-bl-md border border-border bg-card px-3.5 py-2.5 text-sm text-muted-foreground shadow-sm">
                  <span className="inline-flex items-center gap-1">
                    <span className="h-1.5 w-1.5 animate-bounce rounded-full bg-muted-foreground [animation-delay:-0.2s]" />
                    <span className="h-1.5 w-1.5 animate-bounce rounded-full bg-muted-foreground [animation-delay:-0.1s]" />
                    <span className="h-1.5 w-1.5 animate-bounce rounded-full bg-muted-foreground" />
                  </span>
                </div>
              ) : null}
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
                  onClick={onCancelEdit}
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
            {recording ? (
              <p className="mb-2 flex items-center gap-1.5 text-xs font-medium text-destructive">
                <span className="h-2 w-2 animate-pulse rounded-full bg-destructive" />
                Запись… {Math.floor(recordingSeconds / 60)}:
                {String(recordingSeconds % 60).padStart(2, "0")}
              </p>
            ) : null}
            <div className="flex items-end gap-2">
              <div className="relative">
                <Button
                  type="button"
                  variant="outline"
                  size="icon"
                  className="h-11 w-11"
                  disabled={!selected || uploading || recording}
                  aria-label="Добавить вложение"
                  onClick={() => onAttachOpenChange(!attachOpen)}
                >
                  <Plus className="h-4 w-4" />
                </Button>
                {attachOpen ? (
                  <div className="absolute bottom-full left-0 z-20 mb-2 w-48 overflow-hidden rounded-xl border border-border bg-card p-1 shadow-lg">
                    <button
                      type="button"
                      className="flex w-full items-center gap-2 rounded-lg px-2.5 py-2 text-sm hover:bg-muted"
                      onClick={() => mediaInputRef.current?.click()}
                    >
                      <ImageIcon className="h-4 w-4" aria-hidden />
                      Фото / видео
                    </button>
                    <button
                      type="button"
                      className="flex w-full items-center gap-2 rounded-lg px-2.5 py-2 text-sm hover:bg-muted"
                      onClick={() => fileInputRef.current?.click()}
                    >
                      <FileText className="h-4 w-4" aria-hidden />
                      Файл (PDF)
                    </button>
                    <button
                      type="button"
                      className="flex w-full items-center gap-2 rounded-lg px-2.5 py-2 text-sm hover:bg-muted"
                      onClick={() => {
                        onAttachOpenChange(false);
                        onPickLocation();
                      }}
                    >
                      <MapPin className="h-4 w-4" aria-hidden />
                      Геолокация
                    </button>
                  </div>
                ) : null}
              </div>
              <textarea
                value={draft}
                onChange={(event) => onDraftChange(event.target.value)}
                rows={1}
                placeholder={
                  editingId
                    ? "Изменить сообщение…"
                    : conversation.kind === "B2B"
                      ? "Сообщение бизнесу…"
                      : "Ответ клиенту…"
                }
                className="max-h-36 min-h-11 flex-1 resize-y rounded-xl border border-border bg-background px-3 py-2.5 text-sm outline-none focus-visible:ring-2 focus-visible:ring-ring/20"
                onKeyDown={(event) => {
                  if (event.key === "Enter" && !event.shiftKey) {
                    event.preventDefault();
                    if (draft.trim() && !sendPending) onSend();
                  }
                }}
              />
              <Button
                type="button"
                variant={recording ? "outline" : "outline"}
                size="icon"
                className={cn(
                  "h-11 w-11",
                  recording ? "border-destructive text-destructive" : null,
                )}
                disabled={!selected || uploading}
                aria-label={recording ? "Остановить запись" : "Записать голос"}
                onClick={onToggleVoiceRecord}
              >
                {recording ? <Square className="h-4 w-4" /> : <Mic className="h-4 w-4" />}
              </Button>
              <Button
                type="button"
                className="h-11 w-auto px-4"
                disabled={
                  (!draft.trim() && !editingId) || sendPending || !selected
                }
                onClick={onSend}
              >
                <Send className="h-4 w-4" aria-hidden />
                {editingId ? "Сохранить" : "Отправить"}
              </Button>
            </div>
            <input
              ref={mediaInputRef}
              hidden
              type="file"
              accept="image/jpeg,image/png,image/webp,image/gif,video/mp4,video/quicktime,video/webm"
              onChange={onFileChange}
            />
            <input
              ref={fileInputRef}
              hidden
              type="file"
              accept="application/pdf"
              onChange={onFileChange}
            />
          </div>
        </>
      )}
    </div>
  );
}
