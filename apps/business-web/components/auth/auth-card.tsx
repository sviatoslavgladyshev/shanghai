"use client";

import { Building2 } from "lucide-react";
import {
  Badge,
  Card,
  CardContent,
  CardDescription,
  CardFooter,
  CardHeader,
  CardTitle,
} from "@/components/ui";

export function AuthCard({
  title,
  description,
  children,
  footer,
}: {
  title: string;
  description: string;
  children: React.ReactNode;
  footer?: React.ReactNode;
}) {
  return (
    <Card className="w-full border-border bg-card p-6 shadow-sm sm:p-8">
      <CardHeader className="gap-4">
        <div className="hidden items-center gap-3 lg:flex">
          <span className="flex h-10 w-10 items-center justify-center rounded-xl border border-border bg-background">
            <Building2 className="h-5 w-5" strokeWidth={1.75} aria-hidden />
          </span>
          <div className="min-w-0">
            <div className="flex flex-wrap items-center gap-2">
              <p className="text-sm font-semibold tracking-tight text-foreground">
                Ateno Business
              </p>
              <Badge>Для партнёров</Badge>
            </div>
          </div>
        </div>

        <div className="space-y-2">
          <CardTitle>{title}</CardTitle>
          <CardDescription>{description}</CardDescription>
        </div>
      </CardHeader>

      <CardContent>{children}</CardContent>

      {footer ? (
        <CardFooter>
          {footer}
        </CardFooter>
      ) : null}
    </Card>
  );
}
