"use client";

import { useRef, useState } from "react";
import { Camera, Loader2, Trash2 } from "lucide-react";
import { Avatar, AvatarFallback, AvatarImage, Button } from "@/components/ui";
import { cn } from "@/lib/utils";

export function ImageUploadField({
  label,
  hint,
  imageUrl,
  initials,
  shape = "circle",
  disabled,
  onUpload,
  onRemove,
}: {
  label: string;
  hint?: string;
  imageUrl?: string | null;
  initials: string;
  shape?: "circle" | "square";
  disabled?: boolean;
  onUpload: (file: File) => Promise<void>;
  onRemove?: () => Promise<void>;
}) {
  const inputRef = useRef<HTMLInputElement>(null);
  const [busy, setBusy] = useState<"upload" | "remove" | null>(null);
  const [error, setError] = useState("");
  const [preview, setPreview] = useState<string | null>(null);

  const shownUrl = preview || imageUrl || null;
  const rounded = shape === "circle" ? "rounded-full" : "rounded-xl";

  async function handleFile(file: File | undefined) {
    if (!file || busy || disabled) return;
    setError("");
    setBusy("upload");
    const objectUrl = URL.createObjectURL(file);
    setPreview(objectUrl);
    try {
      await onUpload(file);
      setPreview(null);
    } catch (caught) {
      setPreview(null);
      setError(caught instanceof Error ? caught.message : "Не удалось загрузить.");
    } finally {
      URL.revokeObjectURL(objectUrl);
      setBusy(null);
      if (inputRef.current) inputRef.current.value = "";
    }
  }

  async function handleRemove() {
    if (!onRemove || busy || disabled) return;
    setError("");
    setBusy("remove");
    try {
      await onRemove();
      setPreview(null);
    } catch (caught) {
      setError(caught instanceof Error ? caught.message : "Не удалось удалить.");
    } finally {
      setBusy(null);
    }
  }

  return (
    <div className="space-y-3">
      <div>
        <p className="m-0 text-sm font-medium text-foreground">{label}</p>
        {hint ? (
          <p className="m-0 mt-1 text-xs text-muted-foreground">{hint}</p>
        ) : null}
      </div>
      <div className="flex flex-wrap items-center gap-4">
        <Avatar className={cn("h-20 w-20 border-border", rounded)}>
          {shownUrl ? (
            <AvatarImage src={shownUrl} alt="" className={rounded} />
          ) : null}
          <AvatarFallback className={cn("text-base", rounded)}>
            {initials}
          </AvatarFallback>
        </Avatar>
        <div className="flex flex-wrap gap-2">
          <Button
            type="button"
            variant="outline"
            className="h-10 w-auto gap-2"
            disabled={Boolean(busy) || disabled}
            onClick={() => inputRef.current?.click()}
          >
            {busy === "upload" ? (
              <Loader2 className="h-4 w-4 animate-spin" aria-hidden />
            ) : (
              <Camera className="h-4 w-4" aria-hidden />
            )}
            {busy === "upload" ? "Загружаем…" : "Загрузить"}
          </Button>
          {onRemove && (imageUrl || preview) ? (
            <Button
              type="button"
              variant="outline"
              className="h-10 w-auto gap-2"
              disabled={Boolean(busy) || disabled}
              onClick={() => void handleRemove()}
            >
              {busy === "remove" ? (
                <Loader2 className="h-4 w-4 animate-spin" aria-hidden />
              ) : (
                <Trash2 className="h-4 w-4" aria-hidden />
              )}
              Удалить
            </Button>
          ) : null}
        </div>
        <input
          ref={inputRef}
          type="file"
          accept="image/jpeg,image/png,image/webp"
          className="sr-only"
          onChange={(event) => void handleFile(event.target.files?.[0])}
        />
      </div>
      {error ? <p className="m-0 text-sm text-destructive">{error}</p> : null}
    </div>
  );
}
