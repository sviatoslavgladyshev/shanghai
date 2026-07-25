"use client";
import { useEffect, useMemo, useState } from "react";
import { AdminShell } from "@/components/admin-shell";
import { ApiError, adminFetch } from "@/lib/auth";
import { useAdminAuth } from "@/lib/admin-auth-context";

type AdminRole = "super_admin" | "support" | "reviewer";
type InvitationStatus = "pending" | "accepted" | "revoked" | "expired";

type InvitationRow = {
	id: string;
	email: string;
	role: AdminRole;
	status: InvitationStatus;
	deliveryStatus?: "pending" | "sent" | "failed" | "logged" | "disabled";
	providerMessageId?: string | null;
	deliveryErrorCode?: string | null;
	deliveryErrorCategory?: string | null;
	createdAt: string;
	expiresAt: string;
	invitedByEmail?: string;
};

type AdministratorRow = {
	sub: string;
	email: string;
	displayName?: string;
	role: AdminRole;
	status: "active" | "inactive";
	createdAt: string;
};

const roleDescriptions: Record<AdminRole, string> = {
	reviewer: "Read-only access to platform data.",
	support: "Can review data and perform approved support/member-management actions.",
	super_admin: "Full platform administration, including administrator management."
};

export default function Invitations() {
	const auth = useAdminAuth();
	const canManage = auth.admin?.role === "super_admin";
	const [loading, setLoading] = useState(true);
	const [permissionDenied, setPermissionDenied] = useState(false);
	const [networkError, setNetworkError] = useState("");
	const [flash, setFlash] = useState("");

	const [inviteEmail, setInviteEmail] = useState("");
	const [inviteRole, setInviteRole] = useState<AdminRole>("reviewer");
	const [submittingInvite, setSubmittingInvite] = useState(false);

	const [invitations, setInvitations] = useState<InvitationRow[]>([]);
	const [administrators, setAdministrators] = useState<AdministratorRow[]>([]);
	const [pendingRoleBySub, setPendingRoleBySub] = useState<Record<string, AdminRole>>({});

	const emptyInvites = useMemo(() => invitations.length === 0, [invitations.length]);

	async function load(): Promise<void> {
		setLoading(true);
		setNetworkError("");
		setPermissionDenied(false);
		try {
			const [inviteRows, adminRows] = await Promise.all([
				adminFetch<InvitationRow[]>("/platform-admin/invitations"),
				adminFetch<AdministratorRow[]>("/platform-admin/administrators")
			]);
			setInvitations(inviteRows);
			setAdministrators(adminRows);
			setPendingRoleBySub(Object.fromEntries(adminRows.map(row => [row.sub, row.role])));
		} catch (error) {
			if (error instanceof ApiError && error.status === 403) {
				setPermissionDenied(true);
			} else {
				setNetworkError(error instanceof Error ? error.message : String(error));
			}
		} finally {
			setLoading(false);
		}
	}

	useEffect(() => {
		void load();
	}, []);

	async function createInvitation(): Promise<void> {
		const reason = prompt("Required audit reason");
		if (!reason) return;
		setSubmittingInvite(true);
		setFlash("");
		try {
			await adminFetch("/platform-admin/invitations", {
				method: "POST",
				body: JSON.stringify({ email: inviteEmail, role: inviteRole, reason })
			});
			setInviteEmail("");
			setFlash("Invitation created and email delivery triggered.");
			await load();
		} catch (error) {
			setNetworkError(invitationDeliveryMessage(error));
		} finally {
			setSubmittingInvite(false);
		}
	}

	async function invitationAction(id: string, action: "resend" | "revoke"): Promise<void> {
		if (action === "revoke" && !confirm("Revoke this platform-admin invitation?")) return;
		const reason = prompt("Required audit reason");
		if (!reason) return;
		try {
			await adminFetch(`/platform-admin/invitations/${id}/${action}`, {
				method: "POST",
				body: JSON.stringify({ reason })
			});
			setFlash(action === "resend" ? "Invitation resent." : "Invitation revoked.");
			await load();
		} catch (error) {
			setNetworkError(invitationDeliveryMessage(error));
		}
	}

	async function updateAdminRole(sub: string): Promise<void> {
		const nextRole = pendingRoleBySub[sub];
		if (!nextRole) return;
		const reason = prompt("Required audit reason");
		if (!reason) return;
		try {
			await adminFetch(`/platform-admin/administrators/${sub}/role`, {
				method: "PATCH",
				body: JSON.stringify({ role: nextRole, reason })
			});
			setFlash("Administrator role updated.");
			await load();
		} catch (error) {
			setNetworkError(invitationDeliveryMessage(error));
		}
	}

	async function deactivateAdmin(sub: string): Promise<void> {
		if (!confirm("Deactivate this platform administrator?")) return;
		const reason = prompt("Required audit reason");
		if (!reason) return;
		try {
			await adminFetch(`/platform-admin/administrators/${sub}`, {
				method: "DELETE",
				body: JSON.stringify({ reason })
			});
			setFlash("Administrator access updated.");
			await load();
		} catch (error) {
			setNetworkError(invitationDeliveryMessage(error));
		}
	}

	return <AdminShell>
		<div className="top"><h1>Platform administrator access</h1></div>
		{!canManage && <p className="muted">Read-only mode. Only super admins can invite, revoke, change roles, or deactivate administrator access.</p>}
		{flash && <p className="success">{flash}</p>}
		{networkError && <p className="error">{networkError}</p>}
		{permissionDenied && <p className="error">Permission denied. Your account cannot access platform-admin management endpoints.</p>}

		<section className="card stack" style={{ marginBottom: 18 }}>
			<h2>Invite administrator</h2>
			<p className="muted">Assign secure access using role-scoped, single-use invitation links.</p>
			<div className="grid">
				<div>
					<small className="muted">Email</small>
					<input className="input" value={inviteEmail} onChange={event => setInviteEmail(event.target.value)} placeholder="developer@example.com" />
				</div>
				<div>
					<small className="muted">Role</small>
					<select className="input" value={inviteRole} onChange={event => setInviteRole(event.target.value as AdminRole)}>
						<option value="reviewer">Reviewer</option>
						<option value="support">Support</option>
						<option value="super_admin">Super admin</option>
					</select>
				</div>
			</div>
			<div className="stack" style={{ gap: 8 }}>
				<p className="muted"><strong>Reviewer:</strong> {roleDescriptions.reviewer}</p>
				<p className="muted"><strong>Support:</strong> {roleDescriptions.support}</p>
				<p className="muted"><strong>Super admin:</strong> {roleDescriptions.super_admin}</p>
			</div>
			{canManage && <div className="row"><button className="button" disabled={submittingInvite || !inviteEmail.trim()} onClick={() => void createInvitation()}>Invite administrator</button></div>}
		</section>

		<section className="card stack" style={{ marginBottom: 18 }}>
			<h2>Pending invitations</h2>
			{loading && <p className="muted">Loading invitation state…</p>}
			{!loading && emptyInvites && <p className="muted">No platform administrator invitations yet. Invite a developer to give them reviewer, support, or super-admin access.</p>}
			{!loading && !emptyInvites && <div style={{ overflowX: "auto" }}><table><thead><tr>
				<th>Email</th><th>Role</th><th>Status</th><th>Delivery</th><th>Invited by</th><th>Created</th><th>Expires</th><th>Actions</th>
			</tr></thead><tbody>{invitations.map(row => <tr key={row.id}>
				<td>{row.email}</td>
				<td>{row.role}</td>
				<td>{row.status}</td>
				<td>{deliverySummary(row)}</td>
				<td>{row.invitedByEmail ?? "—"}</td>
				<td>{new Date(row.createdAt).toLocaleString()}</td>
				<td>{new Date(row.expiresAt).toLocaleString()}</td>
				<td>{canManage && row.status === "pending" ? <div className="row">
					<button className="button secondary" onClick={() => void invitationAction(row.id, "resend")}>Resend</button>
					<button className="button secondary" onClick={() => void invitationAction(row.id, "revoke")}>Revoke</button>
				</div> : <span className="muted">—</span>}</td>
			</tr>)}</tbody></table></div>}
		</section>

		<section className="card stack">
			<h2>Platform administrators</h2>
			{loading && <p className="muted">Loading administrator records…</p>}
			{!loading && administrators.length === 0 && <p className="muted">No active platform administrators found.</p>}
			{!loading && administrators.length > 0 && <div style={{ overflowX: "auto" }}><table><thead><tr>
				<th>Email</th><th>Display name</th><th>Cognito sub</th><th>Role</th><th>Status</th><th>Created</th><th>Controls</th>
			</tr></thead><tbody>{administrators.map(row => <tr key={row.sub}>
				<td>{row.email}</td>
				<td>{row.displayName ?? "—"}</td>
				<td>{truncateSub(row.sub)}</td>
				<td>{canManage ? <select className="input" value={pendingRoleBySub[row.sub] ?? row.role}
					onChange={event => setPendingRoleBySub(current => ({ ...current, [row.sub]: event.target.value as AdminRole }))}>
					<option value="reviewer">reviewer</option>
					<option value="support">support</option>
					<option value="super_admin">super_admin</option>
				</select> : row.role}</td>
				<td>{row.status}</td>
				<td>{new Date(row.createdAt).toLocaleString()}</td>
				<td>{canManage ? <div className="row">
					<button className="button secondary" onClick={() => void updateAdminRole(row.sub)}>Save role</button>
					<button className="button secondary" onClick={() => void deactivateAdmin(row.sub)}>{row.status === "active" ? "Deactivate" : "Set inactive"}</button>
				</div> : <span className="muted">Read-only</span>}</td>
			</tr>)}</tbody></table></div>}
		</section>
	</AdminShell>;
}

function truncateSub(value: string): string {
	if (value.length <= 16) return value;
	return `${value.slice(0, 8)}…${value.slice(-4)}`;
}

function invitationDeliveryMessage(error: unknown): string {
	if (error instanceof ApiError && error.code === "SES_SANDBOX_RECIPIENT_NOT_VERIFIED") {
		return "Amazon SES is still in sandbox mode. This recipient must be verified in SES before an invitation email can be delivered.";
	}
	return error instanceof Error ? error.message : String(error);
}

function deliverySummary(row: InvitationRow): string {
	if (!row.deliveryStatus || row.deliveryStatus === "pending") return "pending";
	if (row.deliveryStatus === "failed") {
		return row.deliveryErrorCode ? `failed (${row.deliveryErrorCode})` : "failed";
	}
	if (row.deliveryStatus === "sent" && row.providerMessageId) {
		return `sent (${row.providerMessageId})`;
	}
	return row.deliveryStatus;
}
