"use client";

import { FormEvent, useState } from "react";
import { Loader2 } from "lucide-react";
import { Button, FormMessage, Input, Label } from "@/components/ui";

export function ManualCodeForm({
  value,
  onChange,
  onSubmit,
  pending,
  autoFocus,
  fieldError,
}: {
  value: string;
  onChange: (value: string) => void;
  onSubmit: (value: string) => void;
  pending?: boolean;
  autoFocus?: boolean;
  fieldError?: string;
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
    <form onSubmit={handleSubmit} className="space-y-1.5">
      <Label htmlFor="scan-manual-code" className="text-xs text-muted-foreground">
        Или введите код
      </Label>
      <div className="flex gap-2">
        <Input
          id="scan-manual-code"
          value={value}
          autoFocus={autoFocus}
          autoComplete="off"
          spellCheck={false}
          placeholder="AT-DEMO001"
          aria-invalid={Boolean(error)}
          onChange={(event) => {
            onChange(event.target.value);
            if (localError) setLocalError("");
          }}
          className="h-10 flex-1"
        />
        <Button
          type="submit"
          disabled={pending}
          className="h-10 w-auto min-w-[5.5rem] shrink-0 px-3"
        >
          {pending ? <Loader2 className="h-4 w-4 animate-spin" /> : "Найти"}
        </Button>
      </div>
      <FormMessage>{error}</FormMessage>
    </form>
  );
}
