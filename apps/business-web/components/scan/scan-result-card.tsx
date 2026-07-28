"use client";

import Link from "next/link";
import { format } from "date-fns";
import {
  CheckCircle2,
  Loader2,
  QrCode,
  Ticket,
  XCircle,
} from "lucide-react";
import { Alert, Badge, Button } from "@/components/ui";
import type { Booking, Coupon } from "@/lib/api";
import { bookingStatusLabel, bookingStatusTone } from "@/lib/booking-labels";
import { cn } from "@/lib/utils";
import { dateFnsLocale, useLocale } from "@/lib/i18n";

export type CouponLookup = Coupon & {
  code?: string;
  canRedeem?: boolean;
  claim?: { customer_id: string; status: string } | null;
  redemptionCounts?: { total: number; customer: number };
  customerId?: string;
};

export type ScanPreview =
  | { kind: "booking"; booking: Booking; payload: string }
  | { kind: "coupon"; coupon: CouponLookup; payload: string; customerId?: string }
  | { kind: "unresolved"; payload: string; detail: string };

function DetailRow({ label, value }: { label: string; value: React.ReactNode }) {
  return (
    <div className="flex items-start justify-between gap-3 rounded-xl bg-muted/40 px-3.5 py-2.5 text-sm">
      <dt className="shrink-0 text-muted-foreground">{label}</dt>
      <dd className="m-0 text-right font-medium text-foreground">{value}</dd>
    </div>
  );
}

export function ScannerEmptyState({ phoneMode }: { phoneMode?: boolean }) {
  return (
    <div className="flex h-full min-h-[180px] flex-col items-center justify-center px-2 py-6 text-center">
      <span className="mb-3 flex h-12 w-12 items-center justify-center rounded-2xl border border-border bg-muted">
        <QrCode className="h-5 w-5 text-muted-foreground" aria-hidden />
      </span>
      <p className="m-0 text-sm font-semibold text-foreground">Ожидание кода</p>
      <p className="mt-1.5 max-w-[18rem] text-sm text-muted-foreground">
        {phoneMode
          ? "Результат с телефона появится здесь."
          : "Наведите камеру на QR-код или введите код вручную."}
      </p>
    </div>
  );
}

export function ScannerResultPanel({
  children,
  className,
}: {
  children: React.ReactNode;
  className?: string;
}) {
  return (
    <div
      className={cn(
        "flex h-full min-h-0 w-full flex-col overflow-hidden rounded-2xl border border-border bg-muted/10 p-4 sm:p-5",
        className,
      )}
    >
      <p className="m-0 mb-3 shrink-0 text-sm font-semibold text-foreground">Результат</p>
      <div className="min-h-0 flex-1 overflow-y-auto">{children}</div>
    </div>
  );
}

export function ScanResultCard({
  preview,
  searching,
  actionSuccess,
  checkInPending,
  redeemPending,
  onCheckIn,
  onRedeem,
  onScanNext,
}: {
  preview: ScanPreview | null;
  searching?: boolean;
  actionSuccess?: string | null;
  checkInPending?: boolean;
  redeemPending?: boolean;
  onCheckIn?: (code: string) => void;
  onRedeem?: (input: { code: string; couponId: string; customerId?: string }) => void;
  onScanNext?: () => void;
}) {
  const { locale } = useLocale();
  if (searching) {
    return (
      <div
        className="flex min-h-[200px] flex-col items-center justify-center gap-3 py-6 text-center"
        aria-live="polite"
      >
        <Loader2 className="h-6 w-6 animate-spin text-muted-foreground" aria-hidden />
        <p className="m-0 text-sm text-muted-foreground">Проверяем код…</p>
      </div>
    );
  }

  if (actionSuccess) {
    return (
      <div
        className="flex min-h-[200px] flex-col items-center justify-center gap-3 py-6 text-center"
        aria-live="polite"
      >
        <CheckCircle2 className="h-8 w-8 text-emerald-600 dark:text-emerald-400" aria-hidden />
        <div>
          <p className="m-0 text-sm font-semibold text-foreground">{actionSuccess}</p>
          <p className="mt-1 text-sm text-muted-foreground">Можно сканировать следующий код.</p>
        </div>
        <Button
          type="button"
          variant="outline"
          className="h-11 w-auto rounded-xl px-5"
          onClick={onScanNext}
        >
          Сканировать следующий
        </Button>
      </div>
    );
  }

  if (!preview) return <ScannerEmptyState />;

  if (preview.kind === "unresolved") {
    return (
      <div className="space-y-4" aria-live="polite">
        <div className="flex items-start gap-3">
          <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl border border-destructive/20 bg-destructive/10">
            <XCircle className="h-5 w-5 text-destructive" aria-hidden />
          </span>
          <div>
            <p className="m-0 text-sm font-semibold text-foreground">Код недействителен</p>
            <p className="mt-1 text-sm text-muted-foreground">{preview.detail}</p>
          </div>
        </div>
        <code className="block break-all rounded-xl bg-muted/40 px-3.5 py-2.5 font-mono text-xs text-muted-foreground">
          {preview.payload}
        </code>
        <Button type="button" variant="outline" className="h-11 rounded-xl" onClick={onScanNext}>
          Сканировать снова
        </Button>
      </div>
    );
  }

  if (preview.kind === "booking") {
    const booking = preview.booking;
    const status = String(booking?.status ?? "").toUpperCase();
    return (
      <div className="space-y-4" aria-live="polite">
        <div className="flex items-start justify-between gap-3">
          <div className="flex items-start gap-3">
            <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl border border-border bg-muted">
              <QrCode className="h-4 w-4 text-muted-foreground" aria-hidden />
            </span>
            <div>
              <p className="m-0 text-sm font-semibold text-foreground">Бронирование</p>
              <code className="mt-1 block font-mono text-xs text-muted-foreground">
                {booking.confirmation_code}
              </code>
            </div>
          </div>
          <Badge className={cn("rounded-full border", bookingStatusTone(booking.status))}>
            {bookingStatusLabel(booking.status)}
          </Badge>
        </div>

        <dl className="m-0 space-y-2">
          <DetailRow label="Клиент" value={booking.customer_name} />
          <DetailRow
            label="Дата и время"
            value={format(new Date(booking.starts_at), "d MMMM, HH:mm", { locale: dateFnsLocale(locale) })}
          />
          <DetailRow
            label="Гости"
            value={`${booking.party_size} ${booking.party_size === 1 ? "гость" : "гостя"}`}
          />
          <DetailRow label="Статус" value={bookingStatusLabel(booking.status)} />
        </dl>

        <div className="flex flex-col gap-2 pt-1">
          {status === "CONFIRMED" ? (
            <Button
              type="button"
              className="h-11 rounded-xl"
              disabled={checkInPending}
              onClick={() => onCheckIn?.(booking.confirmation_code)}
            >
              {checkInPending ? (
                <>
                  <Loader2 className="h-4 w-4 animate-spin" />
                  Отмечаем…
                </>
              ) : (
                "Отметить прибытие"
              )}
            </Button>
          ) : null}
          {status === "CHECKED_IN" ? (
            <Alert tone="success" className="rounded-xl">
              Гость уже отмечен как прибывший.
            </Alert>
          ) : null}
          {status === "PENDING" ? (
            <Alert tone="info" className="rounded-xl">
              Сначала подтвердите бронирование, затем отметьте прибытие.
            </Alert>
          ) : null}
          <Link
            href="/bookings"
            className="auth-button inline-flex h-11 w-full items-center justify-center rounded-xl border border-border bg-transparent text-sm font-medium !text-foreground no-underline transition-colors duration-150 hover:bg-muted"
            data-variant="outline"
          >
            Открыть бронирование
          </Link>
          <Button type="button" variant="ghost" className="h-11 rounded-xl" onClick={onScanNext}>
            Сканировать следующий
          </Button>
        </div>
      </div>
    );
  }

  const coupon = preview.coupon;
  const title =
    coupon.title.ru ?? coupon.title.en ?? Object.values(coupon.title)[0] ?? "Купон";

  return (
    <div className="space-y-4" aria-live="polite">
      <div className="flex items-start justify-between gap-3">
        <div className="flex items-start gap-3">
          <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl border border-border bg-muted">
            <Ticket className="h-4 w-4 text-muted-foreground" aria-hidden />
          </span>
          <div>
            <p className="m-0 text-sm font-semibold text-foreground">Купон</p>
            <p className="mt-1 text-sm text-muted-foreground">{title}</p>
          </div>
        </div>
        <Badge className="rounded-full">{coupon.status}</Badge>
      </div>

      <dl className="m-0 space-y-2">
        <DetailRow label="Тип" value={coupon.type.replaceAll("_", " ")} />
        <DetailRow
          label="Действует до"
          value={format(new Date(coupon.expires_at), "d MMM yyyy", { locale: dateFnsLocale(locale) })}
        />
        {preview.customerId ? (
          <DetailRow label="Клиент" value={`${preview.customerId.slice(0, 8)}…`} />
        ) : null}
        {coupon.redemptionCounts ? (
          <DetailRow
            label="Использования"
            value={`${coupon.redemptionCounts.customer}/${coupon.redemptionCounts.total || "∞"}`}
          />
        ) : null}
      </dl>

      <div className="flex flex-col gap-2 pt-1">
        {coupon.canRedeem && preview.customerId ? (
          <Button
            type="button"
            className="h-11 rounded-xl"
            disabled={redeemPending}
            onClick={() =>
              onRedeem?.({
                code: preview.payload,
                couponId: coupon.id,
                customerId: preview.customerId,
              })
            }
          >
            {redeemPending ? (
              <>
                <Loader2 className="h-4 w-4 animate-spin" />
                Применяем…
              </>
            ) : (
              "Применить купон"
            )}
          </Button>
        ) : (
          <Alert tone="info" className="rounded-xl">
            {preview.customerId
              ? "Купон нельзя применить сейчас."
              : "Нужен QR из кошелька клиента (с идентификатором гостя)."}
          </Alert>
        )}
        <Button type="button" variant="ghost" className="h-11 rounded-xl" onClick={onScanNext}>
          Сканировать следующий
        </Button>
      </div>
    </div>
  );
}
