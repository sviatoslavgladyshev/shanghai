"use client";
import Link from "next/link";
import { useAdminAuth } from "@/lib/admin-auth-context";
import { ThemeToggle } from "@/lib/theme";

export function AdminShell({ children }: { children: React.ReactNode }) {
  const auth = useAdminAuth();
  if (auth.state === "authenticating")
    return <main className="content">Restoring Cognito session…</main>;
  if (auth.state === "checking-admin-access")
    return <main className="content">Checking administrator access…</main>;
  if (auth.state === "unauthenticated")
    return (
      <main className="content">
        <div className="card stack">
          <h1>Sign in required</h1>
          <Link href="/sign-in">Continue to sign in</Link>
          <ThemeToggle />
        </div>
      </main>
    );
  if (auth.state === "network-error")
    return (
      <main className="content">
        <div className="card stack">
          <h1>Access check unavailable</h1>
          <p>The administrator API could not be reached. Access has not been denied.</p>
          <button className="button" onClick={() => void auth.retry()}>
            Retry access check
          </button>
          <button className="button secondary" onClick={() => void auth.signOut()}>
            Sign out and retry
          </button>
          <ThemeToggle />
        </div>
      </main>
    );
  if (auth.state === "forbidden")
    return (
      <main className="content">
        <div className="card stack">
          <h1>Access denied</h1>
          <p>An active server-side platform administrator record is required.</p>
          <dl>
            <dt>Signed-in email</dt>
            <dd>{auth.identity.email ?? "Unavailable"}</dd>
            <dt>Cognito sub</dt>
            <dd>{truncate(auth.identity.sub)}</dd>
            <dt>API response</dt>
            <dd>{auth.responseStatus ?? "Unavailable"}</dd>
          </dl>
          <button className="button" onClick={() => void auth.retry()}>
            Retry access check
          </button>
          <button className="button secondary" onClick={() => void auth.signOut()}>
            Sign out and retry
          </button>
          <ThemeToggle />
        </div>
      </main>
    );
  return (
    <div className="shell">
      <aside className="nav">
        <div className="brand">Ateno Admin</div>
        <Link href="/">Overview</Link>
        <Link href="/users">Flutter clients</Link>
        <Link href="/businesses">Businesses</Link>
        <Link href="/business-team">Business teams</Link>
        <Link href="/invitations">Invitations</Link>
        <Link href="/audit">Audit</Link>
        <Link href="/support">Support</Link>
        <Link href="/settings">Settings</Link>
        <button className="button secondary" onClick={() => void auth.signOut()}>
          Sign out
        </button>
      </aside>
      <main className="content">
        <div className="top">
          <div />
          <ThemeToggle />
        </div>
        {children}
      </main>
    </div>
  );
}

function truncate(value?: string) {
  return value ? `${value.slice(0, 8)}…${value.slice(-4)}` : "Unavailable";
}
