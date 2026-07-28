"use client";

import { format } from "date-fns";
import { Smartphone } from "lucide-react";
import { Button } from "@/components/ui";
import { cn } from "@/lib/utils";
import { dateFnsLocale, useLocale } from "@/lib/i18n";

export function PhonePairPanel({
  pairQr,
  pairToken,
  expiresAt,
  status,
  regenerating,
  onRegenerate,
  className,
}: {
  pairQr: string;
  pairToken: string;
  expiresAt?: string;
  status: string;
  regenerating?: boolean;
  onRegenerate: () => void;
  className?: string;
}) {
  const { locale } = useLocale();
  return (
    <div
      className={cn(
        "flex h-full min-h-0 min-w-0 flex-col gap-3 overflow-hidden p-1 sm:p-2",
        className,
      )}
    >
      <div className="flex shrink-0 items-start gap-2.5">
        <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl border border-border bg-muted">
          <Smartphone className="h-4 w-4 text-muted-foreground" aria-hidden />
        </span>
        <div className="min-w-0 space-y-0.5">
          <h2 className="m-0 text-sm font-semibold text-foreground sm:text-base">
            Сканировать телефоном
          </h2>
          <p className="m-0 text-xs text-muted-foreground sm:text-sm">
            Откройте QR на телефоне и наведите на код гостя.
          </p>
        </div>
      </div>

      <div className="grid min-h-0 flex-1 gap-3 overflow-hidden min-[720px]:grid-cols-[auto_minmax(0,1fr)] min-[720px]:items-center">
        <div className="mx-auto flex size-[min(100%,11.5rem)] shrink-0 items-center justify-center rounded-2xl border border-border bg-background p-2.5 shadow-sm sm:size-[min(100%,13rem)]">
          {pairQr ? (
            // eslint-disable-next-line @next/next/no-img-element
            <img
              src={pairQr}
              alt="QR для телефона"
              className="size-full rounded-xl object-contain"
            />
          ) : (
            <div className="flex size-full items-center justify-center rounded-xl bg-muted text-xs text-muted-foreground">
              Готовим…
            </div>
          )}
        </div>

        <div className="flex min-h-0 min-w-0 flex-col justify-center gap-3 overflow-hidden">
          <ol className="m-0 space-y-1.5 p-0 text-xs text-muted-foreground sm:text-sm">
            <li className="flex gap-2">
              <span className="font-medium text-foreground">1.</span>
              <span>Отсканируйте этот QR телефоном</span>
            </li>
            <li className="flex gap-2">
              <span className="font-medium text-foreground">2.</span>
              <span>Наведите телефон на код гостя</span>
            </li>
            <li className="flex gap-2">
              <span className="font-medium text-foreground">3.</span>
              <span>Результат появится справа</span>
            </li>
          </ol>

          <div className="space-y-2">
            <div className="space-y-0.5 text-xs sm:text-sm">
              {expiresAt ? (
                <p className="m-0 text-muted-foreground">
                  Сессия до{" "}
                  <span className="font-medium text-foreground">
                    {format(new Date(expiresAt), "HH:mm", { locale: dateFnsLocale(locale) })}
                  </span>
                </p>
              ) : null}
              <p className="m-0 truncate text-muted-foreground" aria-live="polite">
                {status}
              </p>
            </div>

            <div className="flex flex-wrap gap-2">
              <Button
                type="button"
                variant="outline"
                className="h-10 min-w-0 flex-1 rounded-xl px-3"
                disabled={regenerating}
                onClick={onRegenerate}
              >
                Новая ссылка
              </Button>
              {pairToken ? (
                <a
                  className="inline-flex h-10 min-w-0 flex-1 items-center justify-center rounded-xl border border-border px-3 text-sm font-medium text-foreground no-underline transition-colors duration-150 hover:bg-muted focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring/30"
                  href={`/scan/phone?token=${encodeURIComponent(pairToken)}`}
                  target="_blank"
                  rel="noreferrer"
                >
                  Открыть
                </a>
              ) : null}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
