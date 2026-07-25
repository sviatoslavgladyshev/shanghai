"use client";
import { useEffect, useState } from "react";
import { AdminShell } from "@/components/admin-shell";
import { adminFetch } from "@/lib/auth";

type Overview = {
  users: number;
  businesses: number;
  memberships: number;
  pendingInvitations: number;
  bookings?: number;
  conversations?: number;
  coupons?: number;
  publishedCatalogs?: number;
};

const labels: Record<keyof Overview, string> = {
  users: "Users",
  businesses: "Businesses",
  memberships: "Memberships",
  pendingInvitations: "Pending invites",
  bookings: "Bookings",
  conversations: "Conversations",
  coupons: "Coupons",
  publishedCatalogs: "Published catalogs",
};

export default function Overview() {
  const [data, setData] = useState<Overview>();
  useEffect(() => {
    adminFetch<Overview>("/platform-admin/overview").then(setData).catch(() => {});
  }, []);
  return (
    <AdminShell>
      <div className="top">
        <div>
          <p className="muted">PLATFORM</p>
          <h1>Overview</h1>
          <p className="muted">
            Live counts across Flutter customers, business portal, and admin.
          </p>
        </div>
      </div>
      <div className="grid">
        {Object.entries(data ?? {}).map(([key, value]) => (
          <div className="card" key={key}>
            <div className="muted">{labels[key as keyof Overview] ?? key}</div>
            <div className="metric">{value}</div>
          </div>
        ))}
      </div>
    </AdminShell>
  );
}
