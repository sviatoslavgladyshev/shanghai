/** Shared payment method ids + icon paths for business portal. */

export type PaymentMethodId =
  | "Alipay"
  | "WeChat Pay"
  | "Visa"
  | "Mastercard"
  | "UnionPay"
  | "American Express"
  | "Cash";

export type PaymentMethodOption = {
  id: PaymentMethodId;
  /** Public path under /payments/… */
  iconSrc: string | null;
};

export const PAYMENT_OPTIONS: PaymentMethodOption[] = [
  { id: "Alipay", iconSrc: "/payments/alipay.svg" },
  { id: "WeChat Pay", iconSrc: "/payments/wechat-pay.svg" },
  { id: "Visa", iconSrc: "/payments/visa.svg" },
  { id: "Mastercard", iconSrc: "/payments/mastercard.svg" },
  { id: "UnionPay", iconSrc: "/payments/unionpay.svg" },
  { id: "American Express", iconSrc: "/payments/amex.svg" },
  { id: "Cash", iconSrc: null },
];

export const PAYMENT_OPTION_IDS = PAYMENT_OPTIONS.map((o) => o.id);

export function paymentIconSrc(method: string): string | null {
  const hit = PAYMENT_OPTIONS.find(
    (o) => o.id.toLowerCase() === method.trim().toLowerCase(),
  );
  return hit?.iconSrc ?? null;
}
