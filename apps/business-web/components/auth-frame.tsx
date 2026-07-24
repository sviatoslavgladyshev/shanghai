"use client";
import Link from "next/link";
import { Building2 } from "lucide-react";
import { Card } from "./ui";

export function AuthFrame({ title, description, children, footer }: {
  title: string; description: string; children: React.ReactNode;
  footer?: React.ReactNode;
}) {
  return <main className="auth-page"><Card>
    <Link className="auth-logo" href="/sign-in"><Building2/><span>Ateno Business</span></Link>
    <h1>{title}</h1><p>{description}</p>
    {children}{footer && <div className="auth-footer">{footer}</div>}
  </Card></main>;
}
