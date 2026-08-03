"use client";

import { useEffect, useId, useRef, useState } from "react";
import { Check, ChevronDown } from "lucide-react";
import { Input } from "@/components/ui";
import { cn } from "@/lib/utils";
import {
  countryCompactLabel,
  countryLabel,
  formatNationalForCountry,
  PHONE_COUNTRIES,
  type PhoneCountryCode,
} from "@/components/onboarding/phone-country-codes";

function digitsOnly(value: string): string {
  return value.replace(/\D/g, "");
}

function countryById(id: string): PhoneCountryCode {
  return PHONE_COUNTRIES.find((c) => c.id === id) ?? PHONE_COUNTRIES[0]!;
}

function countryByDial(dial: string, preferId?: string): PhoneCountryCode {
  const matches = PHONE_COUNTRIES.filter((c) => c.dial === dial);
  if (preferId) {
    const preferred = matches.find((c) => c.id === preferId);
    if (preferred) return preferred;
  }
  if (dial === "86") return matches.find((c) => c.id === "CN") ?? matches[0]!;
  if (dial === "1") return matches.find((c) => c.id === "US") ?? matches[0]!;
  if (dial === "7") return matches.find((c) => c.id === "RU") ?? matches[0]!;
  return matches[0] ?? PHONE_COUNTRIES[0]!;
}

/** Split stored E.164-ish value into country + national digits. */
export function parsePhoneValue(
  value: string,
  fallbackId = "CN",
): { country: PhoneCountryCode; national: string } {
  const fallback = countryById(fallbackId);
  const raw = value.trim();
  if (!raw) return { country: fallback, national: "" };

  const digits = digitsOnly(raw.startsWith("00") ? raw.slice(2) : raw);
  const sorted = [...PHONE_COUNTRIES].sort(
    (a, b) => b.dial.length - a.dial.length,
  );
  for (const country of sorted) {
    if (digits.startsWith(country.dial)) {
      const resolved = countryByDial(country.dial, country.id);
      return {
        country: resolved,
        national: digits
          .slice(resolved.dial.length)
          .slice(0, resolved.maxDigits),
      };
    }
  }

  return {
    country: fallback,
    national: digits.slice(0, fallback.maxDigits),
  };
}

export function toE164(dial: string, nationalDigits: string): string {
  const national = digitsOnly(nationalDigits);
  if (!national) return "";
  return `+${dial}${national}`;
}

function CountryCodePicker({
  value,
  disabled,
  ariaLabel,
  onChange,
}: {
  value: PhoneCountryCode;
  disabled?: boolean;
  ariaLabel?: string;
  onChange: (next: PhoneCountryCode) => void;
}) {
  const [open, setOpen] = useState(false);
  const [query, setQuery] = useState("");
  const rootRef = useRef<HTMLDivElement | null>(null);
  const listId = useId();

  useEffect(() => {
    if (!open) return;
    function onPointerDown(event: MouseEvent) {
      if (!rootRef.current?.contains(event.target as Node)) {
        setOpen(false);
        setQuery("");
      }
    }
    function onKey(event: KeyboardEvent) {
      if (event.key === "Escape") {
        setOpen(false);
        setQuery("");
      }
    }
    document.addEventListener("mousedown", onPointerDown);
    document.addEventListener("keydown", onKey);
    return () => {
      document.removeEventListener("mousedown", onPointerDown);
      document.removeEventListener("keydown", onKey);
    };
  }, [open]);

  const filtered = (() => {
    const q = query.trim().toLowerCase();
    if (!q) return PHONE_COUNTRIES;
    return PHONE_COUNTRIES.filter(
      (item) =>
        item.name.toLowerCase().includes(q) ||
        item.dial.includes(q) ||
        item.id.toLowerCase().includes(q) ||
        `+${item.dial}`.includes(q),
    );
  })();

  return (
    <div className="relative shrink-0" ref={rootRef}>
      <button
        type="button"
        className={cn(
          "auth-input flex h-12 items-center gap-1.5 rounded-xl border border-border bg-background px-3 pr-8 text-sm",
          disabled && "pointer-events-none opacity-60",
        )}
        disabled={disabled}
        aria-label={ariaLabel}
        aria-haspopup="listbox"
        aria-expanded={open}
        aria-controls={listId}
        onClick={() => setOpen((current) => !current)}
      >
        <span className="whitespace-nowrap">{countryCompactLabel(value)}</span>
        <ChevronDown
          className="pointer-events-none absolute right-2.5 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground"
          strokeWidth={2}
          aria-hidden
        />
      </button>

      {open ? (
        <div
          className="absolute left-0 z-40 mt-1 w-[min(20rem,calc(100vw-2rem))] overflow-hidden rounded-xl border border-border bg-background shadow-lg"
          role="presentation"
        >
          <div className="border-b border-border p-2">
            <Input
              type="search"
              value={query}
              onChange={(event) => setQuery(event.target.value)}
              placeholder="Search country or code"
              className="h-9 rounded-lg"
              autoFocus
            />
          </div>
          <ul
            id={listId}
            role="listbox"
            className="max-h-64 overflow-y-auto py-1"
          >
            {filtered.length === 0 ? (
              <li className="px-3 py-2 text-sm text-muted-foreground">
                No matches
              </li>
            ) : (
              filtered.map((item) => {
                const selected = item.id === value.id;
                return (
                  <li key={item.id} role="option" aria-selected={selected}>
                    <button
                      type="button"
                      className={cn(
                        "flex w-full items-center gap-2 px-3 py-2 text-left text-sm transition-colors hover:bg-muted/60",
                        selected && "bg-muted/40",
                      )}
                      onClick={() => {
                        onChange(item);
                        setOpen(false);
                        setQuery("");
                      }}
                    >
                      <span className="min-w-0 flex-1 truncate">
                        {countryLabel(item)}
                      </span>
                      {selected ? (
                        <Check
                          className="h-4 w-4 shrink-0 text-foreground"
                          aria-hidden
                        />
                      ) : null}
                    </button>
                  </li>
                );
              })
            )}
          </ul>
        </div>
      ) : null}
    </div>
  );
}

export function PhoneCountryInput({
  id,
  value,
  onChange,
  disabled,
  autoFocus,
  className,
  defaultCountryId = "CN",
  "aria-label": ariaLabel,
}: {
  id?: string;
  value: string;
  onChange: (e164: string) => void;
  disabled?: boolean;
  autoFocus?: boolean;
  className?: string;
  defaultCountryId?: string;
  "aria-label"?: string;
}) {
  const [countryId, setCountryId] = useState(
    () => parsePhoneValue(value, defaultCountryId).country.id,
  );
  const country = countryById(countryId);

  useEffect(() => {
    if (!value.trim()) return;
    const next = parsePhoneValue(value, countryId).country.id;
    if (next !== countryId) setCountryId(next);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [value]);

  const nationalDigits = (() => {
    const live = parsePhoneValue(value, countryId);
    if (live.country.id === countryId || live.country.dial === country.dial) {
      return live.national.slice(0, country.maxDigits);
    }
    return digitsOnly(value).slice(0, country.maxDigits);
  })();

  const displayNational = formatNationalForCountry(country.id, nationalDigits);

  function emit(nextCountry: PhoneCountryCode, nextNational: string) {
    onChange(toE164(nextCountry.dial, nextNational));
  }

  return (
    <div className={cn("flex gap-2", className)}>
      <CountryCodePicker
        value={country}
        disabled={disabled}
        ariaLabel={ariaLabel}
        onChange={(next) => {
          setCountryId(next.id);
          emit(next, nationalDigits.slice(0, next.maxDigits));
        }}
      />
      <Input
        id={id}
        type="tel"
        inputMode="tel"
        value={displayNational}
        onChange={(event) => {
          const next = digitsOnly(event.target.value).slice(0, country.maxDigits);
          emit(country, next);
        }}
        placeholder={formatNationalForCountry(
          country.id,
          "8".repeat(Math.min(country.maxDigits, 10)),
        )}
        className="h-12 min-w-0 flex-1 rounded-xl"
        autoFocus={autoFocus}
        disabled={disabled}
        autoComplete="tel-national"
      />
    </div>
  );
}

/** Normalize Telegram to `@handle` (or empty). */
export function formatTelegramHandle(raw: string): string {
  let value = raw.trim().replace(/\s+/g, "");
  if (!value) return "";
  value = value.replace(/^https?:\/\/(www\.)?(t\.me|telegram\.me)\//i, "");
  value = value.replace(/^@+/, "");
  value = value.replace(/[^a-zA-Z0-9_]/g, "");
  return value ? `@${value}` : "";
}

/** WeChat IDs: letters, digits, underscore, hyphen; no spaces. */
export function formatWechatId(raw: string): string {
  return raw.replace(/\s+/g, "").replace(/[^a-zA-Z0-9_-]/g, "");
}

/** Soft email normalize — lowercase, trim spaces. */
export function formatContactEmail(raw: string): string {
  return raw.trim().replace(/\s+/g, "").toLowerCase();
}
