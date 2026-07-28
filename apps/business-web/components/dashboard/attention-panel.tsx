"use client";

import Link from "next/link";
import { AlertCircle, CheckCircle2 } from "lucide-react";
import { cn } from "@/lib/utils";

export type AttentionItem = {
  id: string;
  title: string;
  description: string;
  href: string;
};

export function AttentionPanel({ items }: { items: AttentionItem[] }) {
  return (
    <section className="rounded-xl border border-border bg-card p-4 shadow-sm sm:p-5">
      <div className="mb-3 flex items-center gap-2">
        <AlertCircle className="h-4 w-4 text-muted-foreground" aria-hidden />
        <h2 className="m-0 text-sm font-semibold text-foreground">Требуют внимания</h2>
      </div>

      {items.length === 0 ? (
        <div className="flex items-center gap-2 rounded-lg bg-muted/50 px-3 py-3 text-sm text-muted-foreground">
          <CheckCircle2 className="h-4 w-4 text-emerald-600" aria-hidden />
          Всё в порядке — новых задач нет.
        </div>
      ) : (
        <ul className="m-0 grid list-none gap-2 p-0 sm:grid-cols-2">
          {items.map((item) => (
            <li key={item.id}>
              <Link
                href={item.href}
                className={cn(
                  "flex flex-col gap-1 rounded-lg border border-border px-3 py-3 no-underline transition-colors duration-150",
                  "hover:border-foreground/20 hover:bg-muted/50 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring/30",
                )}
              >
                <span className="text-sm font-medium text-foreground">{item.title}</span>
                <span className="text-xs text-muted-foreground">{item.description}</span>
              </Link>
            </li>
          ))}
        </ul>
      )}
    </section>
  );
}
