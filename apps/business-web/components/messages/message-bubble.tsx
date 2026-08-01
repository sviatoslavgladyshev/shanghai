"use client";

import { useEffect, useRef, useState } from "react";
import { format } from "date-fns";
import { Lock, Pause, Play } from "lucide-react";
import type { Message } from "@/lib/api";
import { cn } from "@/lib/utils";

function VoicePlayer({
  src,
  mine,
}: {
  src: string;
  mine: boolean;
}) {
  const audioRef = useRef<HTMLAudioElement | null>(null);
  const [playing, setPlaying] = useState(false);
  const [speed, setSpeed] = useState(1);
  const [progress, setProgress] = useState(0);
  const [duration, setDuration] = useState(0);

  useEffect(() => {
    const audio = audioRef.current;
    if (!audio) return;
    const onTime = () => setProgress(audio.currentTime);
    const onMeta = () => setDuration(audio.duration || 0);
    const onEnd = () => setPlaying(false);
    audio.addEventListener("timeupdate", onTime);
    audio.addEventListener("loadedmetadata", onMeta);
    audio.addEventListener("ended", onEnd);
    return () => {
      audio.removeEventListener("timeupdate", onTime);
      audio.removeEventListener("loadedmetadata", onMeta);
      audio.removeEventListener("ended", onEnd);
    };
  }, [src]);

  async function toggle() {
    const audio = audioRef.current;
    if (!audio) return;
    if (playing) {
      audio.pause();
      setPlaying(false);
      return;
    }
    await audio.play();
    setPlaying(true);
  }

  function cycleSpeed() {
    const next = speed === 1 ? 1.5 : speed === 1.5 ? 2 : 1;
    setSpeed(next);
    if (audioRef.current) audioRef.current.playbackRate = next;
  }

  const label =
    duration > 0
      ? `${Math.floor(progress / 60)}:${String(Math.floor(progress % 60)).padStart(2, "0")} / ${Math.floor(duration / 60)}:${String(Math.floor(duration % 60)).padStart(2, "0")}`
      : "Голосовое";

  return (
    <div className="mt-1 flex min-w-[200px] items-center gap-2">
      <audio ref={audioRef} src={src} preload="metadata" />
      <button
        type="button"
        className={cn(
          "inline-flex h-8 w-8 items-center justify-center rounded-full",
          mine ? "bg-primary-foreground/15" : "bg-muted",
        )}
        onClick={() => void toggle()}
        aria-label={playing ? "Пауза" : "Воспроизвести"}
      >
        {playing ? <Pause className="h-3.5 w-3.5" /> : <Play className="h-3.5 w-3.5" />}
      </button>
      <div className="min-w-0 flex-1">
        <div className={cn("h-1 overflow-hidden rounded-full", mine ? "bg-primary-foreground/25" : "bg-muted")}>
          <div
            className={cn("h-full rounded-full", mine ? "bg-primary-foreground" : "bg-foreground/70")}
            style={{ width: duration ? `${(progress / duration) * 100}%` : "0%" }}
          />
        </div>
        <p className="m-0 mt-1 text-[11px] opacity-80">{label}</p>
      </div>
      <button
        type="button"
        className="rounded-md px-1.5 py-0.5 text-[11px] font-semibold underline-offset-2 hover:underline"
        onClick={cycleSpeed}
      >
        {speed}x
      </button>
    </div>
  );
}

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

  const attachments = message.attachments ?? [];
  const mediaOnly =
    !deleted &&
    !location &&
    !message.body &&
    attachments.length > 0 &&
    attachments.every(
      (a) =>
        a.mime_type.startsWith("image/") ||
        a.mime_type.startsWith("video/") ||
        a.mime_type.startsWith("audio/"),
    );

  return (
    <article
      className={cn(
        "group w-fit max-w-[85%] rounded-2xl text-sm shadow-sm sm:max-w-[70%]",
        mediaOnly ? "overflow-hidden p-1" : "px-3.5 py-2.5",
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
        ? attachments.map((attachment) => {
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
                  className="mt-1 block max-h-48 w-auto max-w-full rounded-lg"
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
                  className="mt-1 block max-h-48 w-auto max-w-full rounded-lg"
                />
              );
            }
            if (
              attachment.mime_type.startsWith("audio/") &&
              attachment.download_url
            ) {
              return (
                <VoicePlayer
                  key={attachment.id}
                  src={attachment.download_url}
                  mine={mine}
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
                {attachment.file_name}
              </a>
            );
          })
        : null}
      <div
        className={cn(
          "mt-1.5 flex items-center gap-2 text-[11px]",
          mediaOnly ? "px-2 pb-1" : null,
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
        <div className={cn("mt-1.5 hidden gap-2 group-hover:flex", mediaOnly ? "px-2 pb-1" : null)}>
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
