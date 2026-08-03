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
      String(mockState.businessProfile.metro ?? "").trim() || "Yuyuan Garden";
    mockState.businessProfile.metro = metro;
    return { metro };
  }
  if (
    method === "POST" &&
    path === `/businesses/${businessId}/translate-place-fields`
  ) {
    let addressZh = String(
      body.addressZh ?? mockState.businessProfile.addressZh ?? "",
    ).trim();
    let address = String(mockState.businessProfile.address ?? "").trim();
    let metro = String(body.metro ?? mockState.businessProfile.metro ?? "").trim();
    if (/[\u4e00-\u9fff]/.test(address)) {
      if (!addressZh) addressZh = address;
      address = "";
    }
    const metroMatch = addressZh.match(/[（(]([^）)]*?地铁站[^）)]*)[）)]/u);
    if (metroMatch?.[1]) {
      metro = metro || "East Nanjing Road";
      addressZh = addressZh.replace(metroMatch[0], "").replace(/\s{2,}/g, " ").trim();
    }
    if (/[\u4e00-\u9fff]/.test(metro)) {
      metro = "East Nanjing Road";
    }
    if (!address && addressZh) {
      address = "Shanghai Huangpu District Hankou Road 201";
    }
    mockState.businessProfile.address = address;
    mockState.businessProfile.addressZh = addressZh;
    mockState.businessProfile.metro = metro;
    return { address, addressZh, metro };
  }
  if (
    method === "POST" &&
    path === `/businesses/${businessId}/ensure-primary-location`
  ) {
    if (!mockState.locations.length) {
      mockState.locations = [
        {
          id: "loc-ensured",
          businessId,
          name: String(
            mockState.businessProfile.nameZh ||
              mockState.businessProfile.name ||
              "Primary",
          ),
          address: String(
            mockState.businessProfile.addressZh ||
              mockState.businessProfile.address ||
              "",
          ),
          timezone: "Asia/Shanghai",
          capacity: null,
          slotIntervalMinutes: 30,
          active: true,
          latitude: mockState.businessProfile.latitude ?? null,
          longitude: mockState.businessProfile.longitude ?? null,
        },
      ];
      return { created: true, locations: mockState.locations };
    }
    return { created: false, locations: mockState.locations };
  }

  return undefined;
};
