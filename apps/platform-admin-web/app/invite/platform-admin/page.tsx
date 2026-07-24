"use client";
import { useEffect, useState } from "react";
import { ApiError, adminFetch } from "@/lib/auth";

export default function PlatformAdminInviteAcceptPage() {
  const [state, setState] = useState<"loading" | "error">("loading");
  const [message, setMessage] = useState("Validating your invitation…");

  useEffect(() => {
    const params = new URLSearchParams(window.location.search);
    const token = params.get("token")?.trim();
    if (!token) {
      setState("error");
      setMessage("Invitation token is missing.");
      return;
    }

    adminFetch("/platform-admin/invitations/accept", {
      method: "POST",
      body: JSON.stringify({ token })
    }).then(async () => {
      await adminFetch("/platform-admin/me");
      window.location.replace("/");
    }).catch(error => {
      if (error instanceof ApiError && error.status === 401) {
        const next = `${window.location.pathname}${window.location.search}`;
        window.location.assign(`/sign-in?next=${encodeURIComponent(next)}`);
        return;
      }
      setState("error");
      setMessage(error instanceof Error ? error.message : "Invitation acceptance failed.");
    });
  }, []);

  return <main className="content"><div className="card stack" style={{ maxWidth: 640, margin: "12vh auto" }}>
    <h1>Platform administrator invitation</h1>
    <p className={state === "error" ? "error" : "muted"}>{message}</p>
  </div></main>;
}
