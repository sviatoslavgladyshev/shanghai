"use client";

import { AuthCard } from "@/components/auth/auth-card";

/** @deprecated Prefer AuthCard inside AuthShell; kept for invite and legacy pages. */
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
    <main className="relative min-h-svh bg-background">
      <section className="relative flex min-h-svh items-center justify-center px-5 py-10 sm:px-6">
        <div className="w-full max-w-[440px]">
          <AuthCard title={title} description={description} footer={footer}>
            {children}
          </AuthCard>
        </div>
      </section>
    </main>
  );
}
