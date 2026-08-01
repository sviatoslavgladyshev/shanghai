import { TEA_HOUSE_ID } from "../fixtures";
import type { MockHandler } from "../helpers";
import { mockState } from "../state";

export const handleIdentity: MockHandler = ({ method, path, body, businessId }) => {
  if (method === "GET" && path === "/me") {
    return {
      ...mockState.identity,
      memberships: mockState.identity.memberships.map((m) =>
        m.businessId === TEA_HOUSE_ID ? { ...m, businessId } : m,
      ),
    };
  }
  if (method === "PATCH" && path === "/me") {
    if (typeof body.displayName === "string" && body.displayName.trim()) {
      mockState.identity.user.displayName = body.displayName.trim();
      mockState.members = mockState.members.map((member) =>
        member.userSub === mockState.identity.user.sub
          ? { ...member, displayName: mockState.identity.user.displayName }
          : member,
      );
    }
    if (typeof body.lastName === "string" && body.lastName.trim()) {
      mockState.identity.user.lastName = body.lastName.trim();
    }
    return {
      id: mockState.identity.user.sub,
      email: mockState.identity.user.email,
      displayName: mockState.identity.user.displayName,
      lastName: mockState.identity.user.lastName ?? null,
    };
  }

  if (method === "GET" && path === `/businesses/${businessId}`) {
    return { ...mockState.businessProfile, id: businessId, role: "owner" };
  }
  if (method === "PATCH" && path === `/businesses/${businessId}`) {
    Object.assign(mockState.businessProfile, body);
    return { ...mockState.businessProfile, id: businessId };
  }
  if (method === "POST" && path === `/businesses/${businessId}/resolve-metro`) {
    const metro =
      String(mockState.businessProfile.metro ?? "").trim() || "豫园";
    mockState.businessProfile.metro = metro;
    return { metro };
  }

  return undefined;
};
