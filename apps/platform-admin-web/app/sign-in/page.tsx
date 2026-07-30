"use client";
import { login } from "@/lib/auth";
import { ThemeToggle } from "@/lib/theme";

export default function SignIn() {
  const next =
    new URLSearchParams(typeof window === "undefined" ? "" : window.location.search).get("next") ??
    undefined;
  return (
    <main className="content">
      <div className="card stack" style={{ maxWidth: 520, margin: "12vh auto" }}>
        <p className="muted">SECURE OPERATIONS</p>
        <h1>Ateno Platform Admin</h1>
        <p>
          Sign in to verify your identity. The API then checks that you have an active
          platform administrator record.
        </p>
        <button className="button" onClick={() => void login(next)}>
          Continue to sign in
        </button>
        <div className="theme-settings">
          <small className="muted">Appearance</small>
          <ThemeToggle />
        </div>
      </div>
    </main>
  );
}
