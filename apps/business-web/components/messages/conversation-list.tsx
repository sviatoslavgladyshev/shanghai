"use client";

import { Building2, MessageSquare, Search } from "lucide-react";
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

export function ConversationList({
  list,
  selectedId,
  kind,
  listSearch,
  isLoading,
  isError,
  errorMessage,
  mobileShowThread,
  onKindChange,
  onSearchChange,
  onSelect,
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
  onKindChange: (kind: KindFilter) => void;
  onSearchChange: (value: string) => void;
  onSelect: (id: string) => void;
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
            title="Диалогов пока нет"
            description="Новые переписки с клиентами и партнёрами появятся здесь."
            className="py-10"
          />
        ) : null}
        {list.map((conversation) => {
          const name = conversationDisplayName(conversation);
          const unread = Number(conversation.unread_count) > 0;
          const active = selectedId === conversation.id;
          return (
            <button
              key={conversation.id}
              type="button"
              className={cn(
                "flex w-full items-start gap-3 border-b border-border px-3 py-3 text-left transition-colors",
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
  );
}
