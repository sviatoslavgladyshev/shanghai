"use client";

import { useRef, useState } from "react";
import {
  Archive,
  Building2,
  MessageSquare,
  Pin,
  Search,
  Trash2,
} from "lucide-react";
import {
  EmptyState,
  ErrorState,
  InitialsAvatar,
  ListSkeleton,
} from "@/components/shared/empty-state";
import { Input } from "@/components/ui";
import type { Conversation } from "@/lib/api";
import { conversationDisplayName } from "@/lib/business-entities";
import { formatListTime } from "@/lib/format-relative";
import { useLocale } from "@/lib/i18n";
import { cn } from "@/lib/utils";

export type KindFilter = "ALL" | "CUSTOMER" | "B2B" | "UNREAD";

function SwipeRow({
  children,
  pinned,
  archivedView,
  onPin,
  onArchive,
  onHide,
}: {
  children: React.ReactNode;
  pinned?: boolean;
  archivedView?: boolean;
  onPin: () => void;
  onArchive: () => void;
  onHide: () => void;
}) {
  const startX = useRef(0);
  const [offset, setOffset] = useState(0);

  return (
    <div className="relative overflow-hidden border-b border-border">
      <div className="absolute inset-y-0 left-0 flex w-24 items-stretch">
        <button
          type="button"
          className="flex flex-1 flex-col items-center justify-center gap-1 bg-amber-500 text-[11px] font-medium text-white"
          onClick={onPin}
        >
          <Pin className="h-4 w-4" />
          {pinned ? "Открепить" : "Закрепить"}
        </button>
      </div>
      <div className="absolute inset-y-0 right-0 flex w-40 items-stretch">
        <button
          type="button"
          className="flex flex-1 flex-col items-center justify-center gap-1 bg-sky-600 text-[11px] font-medium text-white"
          onClick={onArchive}
        >
          <Archive className="h-4 w-4" />
          {archivedView ? "Вернуть" : "Архив"}
        </button>
        <button
          type="button"
          className="flex flex-1 flex-col items-center justify-center gap-1 bg-destructive text-[11px] font-medium text-destructive-foreground"
          onClick={onHide}
        >
          <Trash2 className="h-4 w-4" />
          Удалить
        </button>
      </div>
      <div
        className="relative bg-card transition-transform"
        style={{ transform: `translateX(${offset}px)` }}
        onTouchStart={(event) => {
          startX.current = event.touches[0]?.clientX ?? 0;
        }}
        onTouchMove={(event) => {
          const x = event.touches[0]?.clientX ?? startX.current;
          const delta = Math.max(-160, Math.min(96, x - startX.current));
          setOffset(delta);
        }}
        onTouchEnd={() => {
          if (offset > 56) onPin();
          else if (offset < -56) {
            // reveal left actions; snap open
            setOffset(offset < -100 ? -160 : -80);
            return;
          }
          setOffset(0);
        }}
        onMouseLeave={() => setOffset(0)}
      >
        {children}
        <div className="absolute right-2 top-2 hidden gap-1 lg:group-hover:flex">
          <button
            type="button"
            className="rounded-md border border-border bg-background px-1.5 py-1 text-[10px]"
            onClick={(e) => {
              e.stopPropagation();
              onPin();
            }}
          >
            {pinned ? "unpin" : "pin"}
          </button>
          <button
            type="button"
            className="rounded-md border border-border bg-background px-1.5 py-1 text-[10px]"
            onClick={(e) => {
              e.stopPropagation();
              onArchive();
            }}
          >
            archive
          </button>
          <button
            type="button"
            className="rounded-md border border-border bg-background px-1.5 py-1 text-[10px] text-destructive"
            onClick={(e) => {
              e.stopPropagation();
              onHide();
            }}
          >
            delete
          </button>
        </div>
      </div>
    </div>
  );
}

export function ConversationList({
  list,
  selectedId,
  kind,
  listSearch,
  isLoading,
  isError,
  errorMessage,
  mobileShowThread,
  showArchived = false,
  onKindChange,
  onSearchChange,
  onShowArchivedChange,
  onSelect,
  onPin,
  onArchive,
  onHide,
  onRetry,
}: {
  list: Conversation[];
  selectedId?: string;
  kind: KindFilter;
  listSearch: string;
  isLoading: boolean;
  isError: boolean;
  errorMessage?: string;
  mobileShowThread: boolean;
  showArchived?: boolean;
  onKindChange: (kind: KindFilter) => void;
  onSearchChange: (value: string) => void;
  onShowArchivedChange?: (value: boolean) => void;
  onSelect: (id: string) => void;
  onPin?: (id: string, pinned: boolean) => void;
  onArchive?: (id: string) => void;
  onHide?: (id: string) => void;
  onRetry: () => void;
}) {
  const { locale } = useLocale();

  return (
    <div
      className={cn(
        "flex w-full min-h-0 flex-col overflow-hidden border-border lg:w-[320px] lg:shrink-0 lg:border-r xl:w-[360px]",
        mobileShowThread ? "hidden lg:flex" : "flex",
      )}
    >
      <div className="shrink-0 space-y-3 border-b border-border p-3">
        <div className="relative">
          <Search
            className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground"
            aria-hidden
          />
          <Input
            value={listSearch}
            onChange={(event) => onSearchChange(event.target.value)}
            placeholder="Поиск по сообщениям"
            className="h-10 rounded-xl pl-9"
            aria-label="Поиск по сообщениям"
          />
        </div>
        <div
          className="grid w-full grid-cols-4 gap-1 rounded-xl bg-muted/50 p-1"
          role="tablist"
          aria-label="Фильтр диалогов"
        >
          {(
            [
              { id: "ALL", label: "Все" },
              { id: "CUSTOMER", label: "Клиенты" },
              { id: "B2B", label: "Бизнесы" },
              { id: "UNREAD", label: "Непроч." },
            ] as const
          ).map((option) => {
            const active = kind === option.id;
            return (
              <button
                key={option.id}
                type="button"
                role="tab"
                aria-selected={active}
                className={cn(
                  "h-8 min-w-0 rounded-lg px-1 text-center text-[11px] font-medium leading-none transition-colors duration-150 sm:text-xs",
                  active
                    ? "bg-background text-foreground shadow-sm"
                    : "text-muted-foreground hover:text-foreground",
                )}
                onClick={() => onKindChange(option.id)}
              >
                <span className="block truncate">{option.label}</span>
              </button>
            );
          })}
        </div>
        {onShowArchivedChange ? (
          <button
            type="button"
            className="text-xs font-medium text-muted-foreground underline-offset-2 hover:text-foreground hover:underline"
            onClick={() => onShowArchivedChange(!showArchived)}
          >
            {showArchived ? "К активным диалогам" : "Архив"}
          </button>
        ) : null}
      </div>

      <div className="min-h-0 flex-1 overflow-y-auto">
        {isLoading ? <ListSkeleton rows={6} /> : null}
        {isError ? (
          <div className="p-3">
            <ErrorState
              message={errorMessage || "Не удалось загрузить диалоги."}
              onRetry={onRetry}
            />
          </div>
        ) : null}
        {!isLoading && !isError && list.length === 0 ? (
          <EmptyState
            icon={MessageSquare}
            title={showArchived ? "Архив пуст" : "Диалогов пока нет"}
            description={
              showArchived
                ? "Свайп влево по диалогу → Архив."
                : "Новые переписки с клиентами и партнёрами появятся здесь."
            }
            className="py-10"
          />
        ) : null}
        {list.map((conversation) => {
          const name = conversationDisplayName(conversation);
          const unread = Number(conversation.unread_count) > 0;
          const active = selectedId === conversation.id;
          const pinned = Boolean(conversation.pinned);
          return (
            <SwipeRow
              key={conversation.id}
              pinned={pinned}
              archivedView={showArchived}
              onPin={() => onPin?.(conversation.id, pinned)}
              onArchive={() => onArchive?.(conversation.id)}
              onHide={() => onHide?.(conversation.id)}
            >
              <button
                type="button"
                className={cn(
                  "group flex w-full items-start gap-3 px-3 py-3 text-left transition-colors",
                  active ? "bg-muted" : "hover:bg-muted/50",
                  unread && !active ? "bg-muted/30" : null,
                )}
                onClick={() => onSelect(conversation.id)}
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
                        "inline-flex min-w-0 items-center gap-1 truncate text-sm text-foreground",
                        unread ? "font-semibold" : "font-medium",
                      )}
                    >
                      {pinned ? <Pin className="h-3 w-3 shrink-0 text-amber-600" /> : null}
                      <span className="truncate">{name}</span>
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
            </SwipeRow>
          );
        })}
      </div>
    </div>
  );
}
