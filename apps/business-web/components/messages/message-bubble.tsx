"use client";

import { format } from "date-fns";
import { Lock } from "lucide-react";
import type { Message } from "@/lib/api";
import { cn } from "@/lib/utils";

export function MessageBubble({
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
