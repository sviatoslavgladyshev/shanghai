"use client";

import Link from "next/link";
import { Building2 } from "lucide-react";
import { ThemeToggle } from "@/lib/theme";
import { Card } from "./ui";

export function AuthFrame({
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
    <main className="auth-page">
      <Card className="w-full max-w-[420px] p-8">
        <div className="auth-topbar">
          <Link className="auth-logo" href="/sign-in">
            <span className="auth-logo-mark" aria-hidden>
              <Building2 size={16} strokeWidth={2} />
            </span>
            <span>Ateno Business</span>
          </Link>
          <ThemeToggle compact />
        </div>
        <h1>{title}</h1>
        <p>{description}</p>
        {children}
        {footer ? <div className="auth-footer">{footer}</div> : null}
      </Card>
    </main>
  );
}
