"use client";

import { Skeleton } from "@/components/ui";
import { cn } from "@/lib/utils";

export type ShellSkeletonVariant =
  | "overview"
  | "table"
  | "form"
  | "scanner"
  | "generic";

function SidebarSkeleton() {
  return (
    <aside className="hidden h-svh w-[268px] shrink-0 flex-col border-r border-border bg-card lg:flex">
      <div className="shrink-0 space-y-3 border-b border-border p-4">
        <div className="flex items-center gap-2.5">
          <Skeleton className="h-9 w-9 rounded-xl" />
          <Skeleton className="h-4 w-28" />
        </div>
        <Skeleton className="h-14 w-full rounded-xl" />
        <Skeleton className="h-10 w-full rounded-lg" />
      </div>
      <div className="flex-1 space-y-2 overflow-hidden p-3">
        {Array.from({ length: 7 }).map((_, index) => (
          <Skeleton key={index} className="h-9 w-full rounded-lg" />
        ))}
      </div>
      <div className="shrink-0 border-t border-border p-3">
        <div className="flex items-center justify-between gap-2">
          <div className="space-y-2">
            <Skeleton className="h-3.5 w-24" />
            <Skeleton className="h-3 w-32" />
          </div>
          <Skeleton className="h-10 w-10 rounded-lg" />
        </div>
      </div>
    </aside>
  );
}

function HeaderSkeleton() {
  return (
    <header className="flex h-14 shrink-0 items-center justify-between border-b border-border px-4 sm:px-6 lg:px-8">
      <div className="space-y-2">
        <Skeleton className="h-3 w-40" />
      </div>
      <div className="flex items-center gap-2">
        <Skeleton className="h-9 w-9 rounded-lg" />
        <Skeleton className="h-9 w-9 rounded-lg" />
      </div>
    </header>
  );
}

function OverviewContentSkeleton() {
  return (
    <div className="space-y-5">
      <div className="space-y-2">
        <Skeleton className="h-4 w-64" />
      </div>
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 xl:grid-cols-4">
        {Array.from({ length: 4 }).map((_, index) => (
          <Skeleton key={index} className="h-[104px] rounded-xl" />
        ))}
      </div>
      <Skeleton className="h-28 w-full rounded-xl" />
      <Skeleton className="h-72 w-full rounded-xl" />
    </div>
  );
}

function TableContentSkeleton() {
  return (
    <div className="space-y-4">
      <Skeleton className="h-8 w-48" />
      <div className="overflow-hidden rounded-xl border border-border">
        <Skeleton className="h-11 w-full rounded-none" />
        {Array.from({ length: 5 }).map((_, index) => (
          <Skeleton
            key={index}
            className="h-14 w-full rounded-none border-t border-border"
          />
        ))}
      </div>
    </div>
  );
}

function FormContentSkeleton() {
  return (
    <div className="mx-auto max-w-2xl space-y-4">
      <Skeleton className="h-8 w-40" />
      <div className="space-y-3 rounded-xl border border-border p-5">
        {Array.from({ length: 4 }).map((_, index) => (
          <div key={index} className="space-y-2">
            <Skeleton className="h-3 w-24" />
            <Skeleton className="h-11 w-full rounded-lg" />
          </div>
        ))}
        <Skeleton className="h-11 w-32 rounded-lg" />
      </div>
    </div>
  );
}

function ScannerContentSkeleton() {
  return (
    <div className="grid h-full min-h-0 gap-3 lg:grid-cols-[minmax(0,1.55fr)_minmax(280px,0.9fr)]">
      <Skeleton className="min-h-[320px] rounded-xl" />
      <Skeleton className="min-h-[320px] rounded-xl" />
    </div>
  );
}

function GenericContentSkeleton() {
  return (
    <div className="space-y-4">
      <Skeleton className="h-8 w-52" />
      <Skeleton className="h-48 w-full rounded-xl" />
      <Skeleton className="h-48 w-full rounded-xl" />
    </div>
  );
}

function ContentSkeleton({ variant }: { variant: ShellSkeletonVariant }) {
  switch (variant) {
    case "overview":
      return <OverviewContentSkeleton />;
    case "table":
      return <TableContentSkeleton />;
    case "form":
      return <FormContentSkeleton />;
    case "scanner":
      return <ScannerContentSkeleton />;
    default:
      return <GenericContentSkeleton />;
  }
}

export function AppShellSkeleton({
  variant = "generic",
  message = "Загружаем данные бизнеса…",
}: {
  variant?: ShellSkeletonVariant;
  message?: string;
}) {
  return (
    <div
      className="flex h-svh overflow-hidden bg-muted/20"
      role="status"
      aria-live="polite"
    >
      <span className="sr-only">{message}</span>
      <SidebarSkeleton />
      <div className="flex min-h-0 min-w-0 flex-1 flex-col overflow-hidden">
        <HeaderSkeleton />
        <main
          className={cn(
            "mx-auto w-full max-w-[1440px] min-h-0 flex-1 overflow-y-auto px-4 py-5 sm:px-6 sm:py-6 lg:px-8",
            variant === "scanner" && "overflow-hidden px-3 py-3 sm:px-5 lg:px-6",
          )}
        >
          <ContentSkeleton variant={variant} />
        </main>
      </div>
    </div>
  );
}

export function RouteContentSkeleton({
  variant = "generic",
}: {
  variant?: ShellSkeletonVariant;
}) {
  return (
    <div role="status" aria-live="polite">
      <span className="sr-only">Загружаем страницу…</span>
      <ContentSkeleton variant={variant} />
    </div>
  );
}
