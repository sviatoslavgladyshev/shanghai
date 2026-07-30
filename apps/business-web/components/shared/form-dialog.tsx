"use client";

import { useEffect, type ReactNode } from "react";
import { createPortal } from "react-dom";
import { X } from "lucide-react";
import { Button } from "@/components/ui";
import { useT } from "@/lib/i18n";
import { cn } from "@/lib/utils";

/** Centered modal dialog using existing design tokens (Radix-free). */
export function FormDialog({
  open,
  onClose,
  title,
  description,
  children,
  footer,
  className,
  overlayClassName,
  bodyClassName,
  size = "md",
}: {
  open: boolean;
  onClose: () => void;
  title: string;
  description?: string;
  children: ReactNode;
  footer?: ReactNode;
  className?: string;
  overlayClassName?: string;
  bodyClassName?: string;
  size?: "md" | "lg" | "xl";
}) {
  const t = useT();
  useEffect(() => {
    if (!open) return;
    const onKey = (event: KeyboardEvent) => {
      if (event.key === "Escape") onClose();
    };
    window.addEventListener("keydown", onKey);
    const previous = document.body.style.overflow;
    document.body.style.overflow = "hidden";
    return () => {
      window.removeEventListener("keydown", onKey);
      document.body.style.overflow = previous;
    };
  }, [open, onClose]);

  if (!open || typeof document === "undefined") return null;

  return createPortal(
    <div className="fixed inset-0 z-[100] flex items-end justify-center sm:items-center sm:p-4">
      <button
        type="button"
        aria-label={t("common.close")}
        className={cn(
          "absolute inset-0 bg-black/55 backdrop-blur-[2px]",
          overlayClassName,
        )}
        onClick={onClose}
      />
      <div
        role="dialog"
        aria-modal="true"
        aria-labelledby="form-dialog-title"
        className={cn(
          "relative flex max-h-[min(92svh,100%)] w-full flex-col rounded-t-2xl border border-border bg-card pb-[env(safe-area-inset-bottom)] shadow-xl sm:max-h-[92svh] sm:rounded-2xl sm:pb-0",
          size === "md" && "sm:max-w-lg",
          size === "lg" && "sm:max-w-2xl",
          size === "xl" && "sm:max-w-3xl",
          className,
        )}
      >
        <div className="flex items-start justify-between gap-3 border-b border-border px-5 py-4 sm:px-6 sm:py-5">
          <div className="min-w-0 space-y-1.5 pr-2">
            <h2
              id="form-dialog-title"
              className="m-0 text-lg font-semibold tracking-tight text-foreground sm:text-xl"
            >
              {title}
            </h2>
            {description ? (
              <p className="m-0 text-sm leading-relaxed text-muted-foreground">
                {description}
              </p>
            ) : null}
          </div>
          <Button
            type="button"
            variant="ghost"
            size="icon"
            className="h-9 w-9 shrink-0 border-0 shadow-none outline-none focus-visible:ring-0 focus-visible:ring-offset-0"
            onClick={onClose}
            aria-label={t("common.close")}
          >
            <X className="h-4 w-4" />
          </Button>
        </div>
        <div
          className={cn(
            "min-h-0 flex-1 overflow-y-auto overscroll-contain px-5 py-5 sm:px-6 sm:py-6",
            bodyClassName,
          )}
        >
          {children}
        </div>
        {footer ? (
          <div className="flex flex-wrap justify-end gap-2.5 border-t border-border px-5 py-4 sm:px-6 sm:py-5">
            {footer}
          </div>
        ) : null}
      </div>
    </div>,
    document.body,
  );
}

export function ConfirmActionDialog({
  open,
  onClose,
  onConfirm,
  title,
  description,
  confirmLabel,
  busy,
  destructive,
}: {
  open: boolean;
  onClose: () => void;
  onConfirm: () => void;
  title: string;
  description: string;
  confirmLabel?: string;
  busy?: boolean;
  destructive?: boolean;
}) {
  const t = useT();
  return (
    <FormDialog
      open={open}
      onClose={onClose}
      title={title}
      description={description}
      size="md"
      footer={
        <>
          <Button
            type="button"
            variant="outline"
            className="h-10 w-auto"
            onClick={onClose}
            disabled={busy}
          >
            {t("common.cancel")}
          </Button>
          <Button
            type="button"
            className={cn(
              "h-10 w-auto",
              destructive && "bg-destructive text-destructive-foreground hover:bg-destructive/90",
            )}
            onClick={onConfirm}
            disabled={busy}
          >
            {busy ? t("common.saving") : confirmLabel ?? t("common.confirm")}
          </Button>
        </>
      }
    >
      <p className="m-0 text-sm text-muted-foreground">{description}</p>
    </FormDialog>
  );
}
