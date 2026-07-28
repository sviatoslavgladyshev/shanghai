"use client";

import Link from "next/link";
import { format } from "date-fns";
import { ru } from "date-fns/locale";
import {
  CheckCircle2,
  Loader2,
  ScanLine,
  Ticket,
  XCircle,
} from "lucide-react";
import { Alert, Badge, Button } from "@/components/ui";
import type { Booking, Coupon } from "@/lib/api";
import { bookingStatusLabel, bookingStatusTone } from "@/lib/booking-labels";
import { cn } from "@/lib/utils";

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
    <div className="grid grid-cols-[120px_1fr] gap-3 text-sm">
      <dt className="text-muted-foreground">{label}</dt>
      <dd className="m-0 font-medium text-foreground">{value}</dd>
    </div>
  );
}

export function ScannerEmptyState({ phoneMode }: { phoneMode?: boolean }) {
  return (
    <>
      <span className="mb-2 flex h-9 w-9 items-center justify-center rounded-lg border border-border bg-muted">
        <ScanLine className="h-4 w-4 text-muted-foreground" aria-hidden />
      </span>
      <p className="m-0 text-sm font-medium text-foreground">Ожидание кода</p>
      <p className="mt-1 max-w-[16rem] text-xs text-muted-foreground">
        {phoneMode
          ? "Результат с телефона появится здесь."
          : "Наведите камеру или введите код слева."}
      </p>
    </>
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
  if (searching) {
    return (
      <div
        className="flex min-h-[260px] flex-col items-center justify-center gap-3 px-4 py-8 text-center"
        aria-live="polite"
      >
        <Loader2 className="h-6 w-6 animate-spin text-muted-foreground" aria-hidden />
        <p className="m-0 text-sm text-muted-foreground">Проверяем код…</p>
      </div>
    );
  }

  if (actionSuccess) {
    return (
      <div className="flex min-h-[260px] flex-col items-center justify-center gap-3 px-4 py-8 text-center" aria-live="polite">
        <CheckCircle2 className="h-8 w-8 text-emerald-600" aria-hidden />
        <div>
          <p className="m-0 text-sm font-semibold text-foreground">{actionSuccess}</p>
          <p className="mt-1 text-sm text-muted-foreground">Можно сканировать следующий код.</p>
        </div>
        <Button type="button" variant="outline" className="w-auto px-4" onClick={onScanNext}>
          Сканировать следующий
        </Button>
      </div>
    );
  }

  if (!preview) return <ScannerEmptyState />;

  if (preview.kind === "unresolved") {
    return (
      <div className="space-y-4 p-1" aria-live="polite">
        <div className="flex items-start gap-3">
          <XCircle className="mt-0.5 h-5 w-5 shrink-0 text-destructive" aria-hidden />
          <div>
            <p className="m-0 text-sm font-semibold text-foreground">Код недействителен</p>
            <p className="mt-1 text-sm text-muted-foreground">{preview.detail}</p>
          </div>
        </div>
        <code className="block break-all rounded-lg bg-muted px-3 py-2 font-mono text-xs text-muted-foreground">
          {preview.payload}
        </code>
        <Button type="button" variant="outline" onClick={onScanNext}>
          Сканировать снова
        </Button>
      </div>
    );
  }

  if (preview.kind === "booking") {
    const booking = preview.booking;
    const status = booking.status.toUpperCase();
    return (
      <div className="space-y-5" aria-live="polite">
        <div className="flex items-start justify-between gap-3">
          <div>
            <p className="m-0 text-sm font-semibold text-foreground">Бронирование найдено</p>
            <code className="mt-1 block font-mono text-xs text-muted-foreground">
              {booking.confirmation_code}
            </code>
          </div>
          <Badge className={cn("border", bookingStatusTone(booking.status))}>
            {bookingStatusLabel(booking.status)}
          </Badge>
        </div>

        <dl className="space-y-3">
          <DetailRow label="Клиент" value={booking.customer_name} />
          <DetailRow
            label="Дата и время"
            value={format(new Date(booking.starts_at), "d MMMM, HH:mm", { locale: ru })}
          />
          <DetailRow
            label="Гости"
            value={`${booking.party_size} ${booking.party_size === 1 ? "гость" : "гостя"}`}
          />
          <DetailRow label="Статус" value={bookingStatusLabel(booking.status)} />
        </dl>

        <div className="flex flex-col gap-2">
          {status === "CONFIRMED" ? (
            <Button
              type="button"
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
            <Alert tone="success">Гость уже отмечен как прибывший.</Alert>
          ) : null}
          {status === "PENDING" ? (
            <Alert tone="info">Сначала подтвердите бронирование, затем отметьте прибытие.</Alert>
          ) : null}
          <Link
            href="/bookings"
            className="auth-button inline-flex h-11 w-full items-center justify-center rounded-lg border border-border bg-transparent text-sm font-medium !text-foreground no-underline hover:bg-muted"
            data-variant="outline"
          >
            Открыть бронирование
          </Link>
          <Button type="button" variant="ghost" onClick={onScanNext}>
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
    <div className="space-y-5" aria-live="polite">
      <div className="flex items-start justify-between gap-3">
        <div className="flex items-start gap-2.5">
          <span className="mt-0.5 flex h-9 w-9 items-center justify-center rounded-lg border border-border bg-muted">
            <Ticket className="h-4 w-4 text-muted-foreground" aria-hidden />
          </span>
          <div>
            <p className="m-0 text-sm font-semibold text-foreground">Купон найден</p>
            <p className="mt-1 text-sm text-muted-foreground">{title}</p>
          </div>
        </div>
        <Badge>{coupon.status}</Badge>
      </div>

      <dl className="space-y-3">
        <DetailRow label="Тип" value={coupon.type.replaceAll("_", " ")} />
        <DetailRow
          label="Действует до"
          value={format(new Date(coupon.expires_at), "d MMM yyyy", { locale: ru })}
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

      <div className="flex flex-col gap-2">
        {coupon.canRedeem && preview.customerId ? (
          <Button
            type="button"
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
          <Alert tone="info">
            {preview.customerId
              ? "Купон нельзя применить сейчас."
              : "Нужен QR из кошелька клиента (с идентификатором гостя)."}
          </Alert>
        )}
        <Button type="button" variant="ghost" onClick={onScanNext}>
          Сканировать следующий
        </Button>
      </div>
    </div>
  );
}
