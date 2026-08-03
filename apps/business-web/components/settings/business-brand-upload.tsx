"use client";

import { useRef, useState } from "react";
import { Camera, ImageIcon, Loader2, Plus, Trash2, X } from "lucide-react";
import { Button } from "@/components/ui";
import { useT } from "@/lib/i18n";
import { mediaUploadErrorMessage } from "@/lib/media-upload";
import { cn } from "@/lib/utils";

const MAX_BANNERS = 8;

export type BrandBanner = { id: string; url: string };

/**
 * Combined banner carousel + logo uploader styled like the app business header.
 */
export function BusinessBrandUpload({
  banners,
  logoUrl,
  initials,
  disabled,
  onUploadLogo,
  onUploadBanner,
  onRemoveLogo,
  onRemoveBanner,
}: {
  banners: BrandBanner[];
  logoUrl?: string | null;
  initials: string;
  disabled?: boolean;
  onUploadLogo: (file: File) => Promise<void>;
  onUploadBanner: (file: File) => Promise<void>;
  onRemoveLogo?: () => Promise<void>;
  onRemoveBanner: (bannerId: string) => Promise<void>;
}) {
  const t = useT();
  const logoInputRef = useRef<HTMLInputElement>(null);
  const bannerInputRef = useRef<HTMLInputElement>(null);
  const [busy, setBusy] = useState<
    "logo" | "banner" | "removeLogo" | `removeBanner:${string}` | null
  >(null);
  const [error, setError] = useState("");
  const [logoPreview, setLogoPreview] = useState<string | null>(null);
  const [pendingBannerPreview, setPendingBannerPreview] = useState<string | null>(
    null,
  );
  const [activeIndex, setActiveIndex] = useState(0);

  const shownLogo = logoPreview || logoUrl || null;
  const atLimit = banners.length >= MAX_BANNERS;
  const safeIndex =
    banners.length === 0
      ? 0
      : Math.min(activeIndex, banners.length - 1);
  const activeBanner = banners[safeIndex] ?? null;
  const shownBanner = pendingBannerPreview || activeBanner?.url || null;

  async function runUploadLogo(file: File | undefined) {
    if (!file || busy || disabled) return;
    setError("");
    setBusy("logo");
    const objectUrl = URL.createObjectURL(file);
    setLogoPreview(objectUrl);
    try {
      await onUploadLogo(file);
      setLogoPreview(null);
    } catch (caught) {
      setLogoPreview(null);
      setError(mediaUploadErrorMessage(caught, t));
    } finally {
      URL.revokeObjectURL(objectUrl);
      setBusy(null);
    }
  }

  async function runUploadBanner(file: File | undefined) {
    if (!file || busy || disabled || atLimit) return;
    setError("");
    setBusy("banner");
    const objectUrl = URL.createObjectURL(file);
    setPendingBannerPreview(objectUrl);
    try {
      await onUploadBanner(file);
      setPendingBannerPreview(null);
      setActiveIndex(banners.length);
    } catch (caught) {
      setPendingBannerPreview(null);
      setError(mediaUploadErrorMessage(caught, t));
    } finally {
      URL.revokeObjectURL(objectUrl);
      setBusy(null);
    }
  }

  async function runRemoveLogo() {
    if (!onRemoveLogo || busy || disabled) return;
    setError("");
    setBusy("removeLogo");
    try {
      await onRemoveLogo();
      setLogoPreview(null);
    } catch (caught) {
      setError(mediaUploadErrorMessage(caught, t));
    } finally {
      setBusy(null);
    }
  }

  async function runRemoveBanner(bannerId: string) {
    if (busy || disabled) return;
    setError("");
    setBusy(`removeBanner:${bannerId}`);
    try {
      await onRemoveBanner(bannerId);
      setActiveIndex((prev) => Math.max(0, prev - (prev > 0 ? 1 : 0)));
    } catch (caught) {
      setError(mediaUploadErrorMessage(caught, t));
    } finally {
      setBusy(null);
    }
  }

  return (
    <div className="space-y-3">
      <div>
        <p className="m-0 text-sm font-semibold text-foreground">
          {t("pages.settings.brandMediaTitle")}
        </p>
        <p className="m-0 mt-1 text-xs text-muted-foreground">
          {t("pages.settings.brandMediaHint")}
        </p>
      </div>

      <div className="overflow-hidden rounded-2xl border border-border bg-card shadow-sm">
        <div className="relative">
          <div className="relative h-36 w-full bg-muted sm:h-44">
            {shownBanner ? (
              // eslint-disable-next-line @next/next/no-img-element
              <img
                src={shownBanner}
                alt=""
                className="h-full w-full object-cover"
              />
            ) : (
              <div className="flex h-full flex-col items-center justify-center gap-2 text-muted-foreground">
                <ImageIcon className="h-8 w-8 opacity-50" aria-hidden />
                <span className="text-xs">{t("media.bannerPlaceholder")}</span>
              </div>
            )}

            {banners.length > 1 && !pendingBannerPreview ? (
              <div className="absolute bottom-3 left-1/2 flex -translate-x-1/2 gap-1.5">
                {banners.map((banner, index) => (
                  <button
                    key={banner.id}
                    type="button"
                    aria-label={t("pages.settings.bannerOf", {
                      n: index + 1,
                      m: banners.length,
                    })}
                    className={cn(
                      "h-1.5 rounded-full transition-all",
                      index === safeIndex
                        ? "w-4 bg-white shadow-sm"
                        : "w-1.5 bg-white/55 hover:bg-white/80",
                    )}
                    onClick={() => setActiveIndex(index)}
                  />
                ))}
              </div>
            ) : null}

            <div className="absolute right-3 top-3 flex gap-2">
              <Button
                type="button"
                size="sm"
                variant="secondary"
                className="h-8 rounded-lg bg-background/90 shadow-sm backdrop-blur"
                disabled={Boolean(busy) || disabled || atLimit}
                onClick={() => bannerInputRef.current?.click()}
              >
                {busy === "banner" ? (
                  <Loader2 className="h-3.5 w-3.5 animate-spin" aria-hidden />
                ) : (
                  <Plus className="h-3.5 w-3.5" aria-hidden />
                )}
                {t("pages.settings.addBanner")}
              </Button>
            </div>
          </div>

          <div className="relative px-4 pb-3 pt-0">
            <div className="-mt-10 flex items-end gap-4">
              <div
                className={cn(
                  "relative z-10 h-20 w-20 shrink-0 overflow-hidden rounded-2xl bg-muted shadow-lg",
                  "ring-2 ring-white dark:ring-zinc-950",
                  "outline outline-1 outline-black/25 dark:outline-white/30",
                  "border border-black/10 dark:border-white/15",
                )}
              >
                {shownLogo ? (
                  // eslint-disable-next-line @next/next/no-img-element
                  <img
                    src={shownLogo}
                    alt=""
                    className="h-full w-full object-cover"
                  />
                ) : (
                  <div className="flex h-full items-center justify-center text-lg font-semibold text-muted-foreground">
                    {initials.slice(0, 2)}
                  </div>
                )}
              </div>
              <div className="mb-1 flex flex-wrap gap-2 pb-1">
                <Button
                  type="button"
                  size="sm"
                  variant="outline"
                  className="h-8 rounded-lg"
                  disabled={Boolean(busy) || disabled}
                  onClick={() => logoInputRef.current?.click()}
                >
                  {busy === "logo" ? (
                    <Loader2 className="h-3.5 w-3.5 animate-spin" aria-hidden />
                  ) : (
                    <Camera className="h-3.5 w-3.5" aria-hidden />
                  )}
                  {t("pages.settings.logoUploadShort")}
                </Button>
                {onRemoveLogo && (logoUrl || logoPreview) ? (
                  <Button
                    type="button"
                    size="sm"
                    variant="outline"
                    className="h-8 rounded-lg"
                    disabled={Boolean(busy) || disabled}
                    onClick={() => void runRemoveLogo()}
                  >
                    {busy === "removeLogo" ? (
                      <Loader2 className="h-3.5 w-3.5 animate-spin" aria-hidden />
                    ) : (
                      <Trash2 className="h-3.5 w-3.5" aria-hidden />
                    )}
                  </Button>
                ) : null}
              </div>
            </div>
          </div>

          {banners.length > 0 ? (
            <div className="flex gap-2 overflow-x-auto border-t border-border bg-muted/40 px-3 py-2.5">
              {banners.map((banner, index) => {
                const removing = busy === `removeBanner:${banner.id}`;
                return (
                  <div
                    key={banner.id}
                    className={cn(
                      "group relative h-12 w-20 shrink-0 overflow-hidden rounded-lg border bg-muted",
                      index === safeIndex
                        ? "border-foreground/40 ring-2 ring-foreground/20"
                        : "border-border",
                    )}
                  >
                    <button
                      type="button"
                      className="h-full w-full"
                      disabled={Boolean(busy) || disabled}
                      onClick={() => setActiveIndex(index)}
                      aria-label={t("pages.settings.bannerOf", {
                        n: index + 1,
                        m: banners.length,
                      })}
                    >
                      {/* eslint-disable-next-line @next/next/no-img-element */}
                      <img
                        src={banner.url}
                        alt=""
                        className="h-full w-full object-cover"
                      />
                    </button>
                    <button
                      type="button"
                      className="absolute right-0.5 top-0.5 inline-flex h-5 w-5 items-center justify-center rounded-md bg-background/90 text-foreground shadow-sm backdrop-blur opacity-90 transition hover:opacity-100 disabled:opacity-50"
                      disabled={Boolean(busy) || disabled}
                      aria-label={t("pages.settings.removeBanner")}
                      onClick={() => void runRemoveBanner(banner.id)}
                    >
                      {removing ? (
                        <Loader2 className="h-3 w-3 animate-spin" aria-hidden />
                      ) : (
                        <X className="h-3 w-3" aria-hidden />
                      )}
                    </button>
                  </div>
                );
              })}
              {!atLimit ? (
                <button
                  type="button"
                  className="inline-flex h-12 w-20 shrink-0 flex-col items-center justify-center gap-0.5 rounded-lg border border-dashed border-border bg-background text-muted-foreground transition hover:border-foreground/30 hover:text-foreground disabled:opacity-50"
                  disabled={Boolean(busy) || disabled}
                  onClick={() => bannerInputRef.current?.click()}
                >
                  <Plus className="h-3.5 w-3.5" aria-hidden />
                  <span className="text-[10px] font-medium">
                    {t("pages.settings.addBanner")}
                  </span>
                </button>
              ) : null}
            </div>
          ) : null}

          <p className="m-0 px-4 py-3 text-xs text-muted-foreground">
            {t("pages.settings.brandMediaSpecs")}
          </p>
        </div>
      </div>

      <input
        ref={bannerInputRef}
        type="file"
        accept="image/jpeg,image/png,image/webp"
        className="sr-only"
        onChange={(event) => {
          const file = event.target.files?.[0];
          event.target.value = "";
          void runUploadBanner(file);
        }}
      />
      <input
        ref={logoInputRef}
        type="file"
        accept="image/jpeg,image/png,image/webp"
        className="sr-only"
        onChange={(event) => {
          const file = event.target.files?.[0];
          event.target.value = "";
          void runUploadLogo(file);
        }}
      />
      {error ? <p className="m-0 text-sm text-destructive">{error}</p> : null}
    </div>
  );
}
