"use client";
import { useEffect, useState } from "react";
import { AdminShell } from "@/components/admin-shell";
import { adminFetch, logout } from "@/lib/auth";
import { ThemeToggle } from "@/lib/theme";

type Admin = { sub: string; role: string };

export default function Settings() {
  const [admin, setAdmin] = useState<Admin>();
  const [error, setError] = useState("");
  useEffect(() => {
    adminFetch<Admin>("/platform-admin/me")
      .then(setAdmin)
      .catch((e: Error) => setError(e.message));
  }, []);
  return (
    <AdminShell>
      <h1>Admin profile & settings</h1>
      {error && <p className="error">{error}</p>}
      <div className="grid">
        <section className="card stack">
          <h2>Appearance</h2>
          <p className="muted">Light, dark, or follow the system preference.</p>
          <ThemeToggle />
        </section>
        <section className="card stack">
          <h2>Server-authorized identity</h2>
          <div>
            <small className="muted">Cognito sub</small>
            <p>{admin?.sub ?? "Loading…"}</p>
          </div>
          <div>
            <small className="muted">Platform role</small>
            <p>{admin?.role ?? "—"}</p>
          </div>
          <p className="muted">
            Role and status can only be changed through an audited server-side bootstrap/support
            operation.
          </p>
        </section>
        <section className="card stack">
          <h2>Session</h2>
          <p>Sign out revokes the local Amplify session and returns to the dedicated admin login.</p>
          <button className="button" onClick={() => void logout()}>
            Sign out securely
          </button>
        </section>
      </div>
    </AdminShell>
  );
}
