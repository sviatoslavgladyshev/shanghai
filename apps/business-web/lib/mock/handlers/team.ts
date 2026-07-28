import { isoDaysFromNow, type MockInvitation } from "../fixtures";
import type { MockHandler } from "../helpers";
import { mockState } from "../state";

export const handleTeam: MockHandler = ({ method, path, body, businessId }) => {
  if (method === "GET" && path === `/businesses/${businessId}/members`) {
    return mockState.members;
  }
  if (method === "PATCH" && path.match(new RegExp(`^/businesses/${businessId}/members/[^/]+$`))) {
    const userSub = path.split("/").pop()!;
    mockState.members = mockState.members.map((member) => {
      if (member.userSub !== userSub) return member;
      return {
        ...member,
        role: typeof body.role === "string" ? body.role : member.role,
        status: typeof body.status === "string" ? body.status : member.status,
      };
    });
    const updated = mockState.members.find((member) => member.userSub === userSub);
    return updated ?? { userSub, role: body.role, status: body.status };
  }
  if (method === "DELETE" && path.match(new RegExp(`^/businesses/${businessId}/members/[^/]+$`))) {
    const userSub = path.split("/").pop()!;
    mockState.members = mockState.members.filter((member) => member.userSub !== userSub);
    return { ok: true };
  }

  if (method === "GET" && path === `/businesses/${businessId}/invitations`) {
    return mockState.invitations;
  }
  if (method === "POST" && path === `/businesses/${businessId}/invitations`) {
    const created: MockInvitation = {
      id: `90000000-0000-4000-8000-${String(Date.now()).slice(-12)}`,
      email: String(body.email ?? "").trim().toLowerCase(),
      role: String(body.role ?? "staff"),
      status: "pending",
      deliveryStatus: "sent",
      invitedBy: mockState.identity.user.displayName,
      createdAt: new Date().toISOString(),
      expiresAt: isoDaysFromNow(14),
    };
    mockState.invitations = [created, ...mockState.invitations];
    return { invitation: created, deliveryStatus: "sent" };
  }
  if (
    method === "POST" &&
    path.match(new RegExp(`^/businesses/${businessId}/invitations/[^/]+/resend$`))
  ) {
    const invitationId = path.split("/")[4];
    mockState.invitations = mockState.invitations.map((row) =>
      row.id === invitationId
        ? { ...row, deliveryStatus: "sent", createdAt: row.createdAt }
        : row,
    );
    return { id: invitationId, status: "pending", deliveryStatus: "sent" };
  }
  if (
    method === "POST" &&
    path.match(new RegExp(`^/businesses/${businessId}/invitations/[^/]+/revoke$`))
  ) {
    const invitationId = path.split("/")[4];
    mockState.invitations = mockState.invitations.map((row) =>
      row.id === invitationId ? { ...row, status: "revoked" } : row,
    );
    return { id: invitationId, status: "revoked" };
  }

  if (method === "GET" && path === `/businesses/${businessId}/staff`) {
    return mockState.staff;
  }
  if (method === "GET" && path === `/businesses/${businessId}/team`) {
    return [
      {
        userId: mockState.identity.user.sub,
        email: mockState.identity.user.email,
        role: "owner",
        status: "active",
      },
    ];
  }

  return undefined;
};
