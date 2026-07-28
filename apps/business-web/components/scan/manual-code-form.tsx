"use client";

import { FormEvent, useState } from "react";
import { Loader2, ScanLine, Search } from "lucide-react";
import { Button, FormMessage, Input, Label } from "@/components/ui";
import { cn } from "@/lib/utils";

export function ManualCodeForm({
  value,
  onChange,
  onSubmit,
  pending,
  autoFocus,
  fieldError,
  className,
}: {
  value: string;
  onChange: (value: string) => void;
  onSubmit: (value: string) => void;
  pending?: boolean;
  autoFocus?: boolean;
  fieldError?: string;
  className?: string;
}) {
  const [localError, setLocalError] = useState("");

  function handleSubmit(event: FormEvent) {
    event.preventDefault();
    const next = value.trim();
    setLocalError("");
    if (!next) {
      setLocalError("Введите код.");
      return;
    }
    if (next.length < 3) {
      setLocalError("Проверьте формат кода.");
      return;
    }
    onSubmit(next);
  }

  const error = fieldError || localError;

  return (
    <form onSubmit={handleSubmit} className={cn("space-y-2", className)}>
      <div className="space-y-0.5">
        <Label htmlFor="scan-manual-code" className="text-sm font-medium text-foreground">
          Введите код вручную
        </Label>
        <p className="m-0 text-xs text-muted-foreground sm:text-sm">
          Используйте код бронирования или купона.
        </p>
      </div>
      <div className="flex flex-col gap-2 sm:flex-row">
        <div className="relative min-w-0 flex-1">
          <ScanLine
            className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground"
            aria-hidden
          />
          <Input
            id="scan-manual-code"
            value={value}
            autoFocus={autoFocus}
            autoComplete="off"
            spellCheck={false}
            placeholder="Например, AT-DEMO001"
            aria-invalid={Boolean(error)}
            onChange={(event) => {
              onChange(event.target.value);
              if (localError) setLocalError("");
            }}
            className="h-11 rounded-xl bg-background pl-9"
          />
        </div>
        <Button
          type="submit"
          disabled={pending}
          className="h-11 w-full shrink-0 rounded-xl px-5 sm:w-auto"
        >
          {pending ? (
            <Loader2 className="h-4 w-4 animate-spin" />
          ) : (
            <>
              <Search className="h-4 w-4" aria-hidden />
              Найти
            </>
          )}
        </Button>
      </div>
      <FormMessage>{error}</FormMessage>
    </form>
  );
}
