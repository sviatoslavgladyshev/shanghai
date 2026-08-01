"use client";

import { useRef, useState } from "react";
import { Camera, Loader2, Trash2 } from "lucide-react";
import { Avatar, AvatarFallback, AvatarImage, Button } from "@/components/ui";
import { useT } from "@/lib/i18n";
import { mediaUploadErrorMessage } from "@/lib/media-upload";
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
  shape?: "circle" | "square" | "banner";
  disabled?: boolean;
  onUpload: (file: File) => Promise<void>;
  onRemove?: () => Promise<void>;
}) {
  const t = useT();
  const inputRef = useRef<HTMLInputElement>(null);
  const [busy, setBusy] = useState<"upload" | "remove" | null>(null);
  const [error, setError] = useState("");
  const [preview, setPreview] = useState<string | null>(null);

  const shownUrl = preview || imageUrl || null;
  const isBanner = shape === "banner";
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
      setError(mediaUploadErrorMessage(caught, t));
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
      setError(mediaUploadErrorMessage(caught, t));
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
      <div className={cn("flex flex-wrap items-center gap-4", isBanner && "flex-col items-stretch sm:flex-row")}>
        {isBanner ? (
          <div
            className={cn(
              "relative h-28 w-full overflow-hidden rounded-xl border border-border bg-muted sm:max-w-md",
            )}
          >
            {shownUrl ? (
              // eslint-disable-next-line @next/next/no-img-element
              <img src={shownUrl} alt="" className="h-full w-full object-cover" />
            ) : (
              <div className="flex h-full items-center justify-center text-xs text-muted-foreground">
                {t("media.bannerPlaceholder")}
              </div>
            )}
          </div>
        ) : (
          <Avatar className={cn("h-20 w-20 border-border", rounded)}>
            {shownUrl ? (
              <AvatarImage src={shownUrl} alt="" className={cn("object-cover", rounded)} />
            ) : null}
            <AvatarFallback className={cn("text-base", rounded)}>
              {initials}
            </AvatarFallback>
          </Avatar>
        )}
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
            {busy === "upload" ? t("media.uploading") : t("media.upload")}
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
              {t("media.remove")}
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
