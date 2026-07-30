import type { MockHandler } from "../helpers";
import { mockState } from "../state";

export const handleLocations: MockHandler = ({
  method,
  path,
  params,
  body,
  businessId,
}) => {
  if (method === "GET" && path === "/business/amap/map-config") {
    return {
      enabled: true,
      webKey: null,
      securityCode: null,
      searchEnabled: true,
    };
  }
  if (method === "GET" && path === "/business/amap/search") {
    const q = (params.get("q") ?? "").toLowerCase();
    const catalog = [
      {
        id: "B000A83C1K",
        name: "Shanghai Tower",
        address: "Shanghai Pudong Lujiazui",
        city: "上海",
        district: "浦东新区",
        nameZh: "上海中心大厦",
        categoryName: "Landmark",
        telephone: "021-2065-6999",
        distanceMeters: 850,
        latitude: 31.2335,
        longitude: 121.5055,
      },
      {
        id: "B000A7O1A1",
        name: "Jing'an Temple",
        address: "1686 Nanjing West Road, Jing'an",
        city: "上海",
        district: "静安区",
        nameZh: "静安寺",
        categoryName: "Attraction",
        telephone: "021-6256-6366",
        distanceMeters: 1400,
        latitude: 31.2232,
        longitude: 121.4455,
      },
      {
        id: "B000A8UIN8",
        name: "The Bund",
        address: "Zhongshan East 1st Road",
        city: "上海",
        district: "黄浦区",
        nameZh: "外滩",
        categoryName: "Attraction",
        telephone: null,
        distanceMeters: 2100,
        latitude: 31.2403,
        longitude: 121.4905,
      },
    ];
    return catalog.filter(
      (item) =>
        !q ||
        item.name.toLowerCase().includes(q) ||
        item.address.toLowerCase().includes(q),
    );
  }
  if (method === "GET" && path.match(/^\/business\/amap\/poi\/[^/]+$/)) {
    const id = path.split("/").pop()!;
    const poi = {
      B000A83C1K: { name: "Shanghai Tower", nameZh: "上海中心大厦", address: "Shanghai Pudong Lujiazui", city: "上海", district: "浦东新区", latitude: 31.2335, longitude: 121.5055 },
      B000A7O1A1: { name: "Jing'an Temple", nameZh: "静安寺", address: "1686 Nanjing West Road, Jing'an", city: "上海", district: "静安区", latitude: 31.2232, longitude: 121.4455 },
    }[id] ?? { name: "The Bund", nameZh: "外滩", address: "Zhongshan East 1st Road", city: "上海", district: "黄浦区", latitude: 31.2403, longitude: 121.4905 };
    return { ...poi, id, amapPoiId: id, addressZh: poi.address, province: "上海市", telephone: null, categoryName: "Attraction", amapTypeCode: "110000" };
  }
  if (method === "POST" && path === "/business/amap/import") {
    const id = `10000000-0000-4000-8000-${Date.now()}`;
    const name = String(body.nameRu ?? "Imported business");
    return { business: { id, name }, membership: { businessId: id, businessName: name, role: "owner", status: "active" } };
  }

  if (method === "GET" && path === `/businesses/${businessId}/locations`) {
    return mockState.locations;
  }

  if (method === "GET" && path === "/business/locations") {
    const includeInactive = params.get("includeInactive") === "true";
    return includeInactive
      ? mockState.locations
      : mockState.locations.filter((l) => l.active);
  }
  if (method === "POST" && path === "/business/locations") {
    const created = {
      id: `20000000-0000-4000-8000-${Date.now()}`,
      businessId,
      name: String(body.name ?? "Локация"),
      address: String(body.address ?? ""),
      timezone: String(body.timezone ?? "Asia/Shanghai"),
      capacity: body.capacity !== undefined ? Number(body.capacity) : null,
      slotIntervalMinutes: Number(body.slotIntervalMinutes ?? 30),
      active: body.active !== false,
      latitude:
        body.latitude !== undefined && body.latitude !== null
          ? Number(body.latitude)
          : null,
      longitude:
        body.longitude !== undefined && body.longitude !== null
          ? Number(body.longitude)
          : null,
      amapPlaceId:
        body.amapPlaceId !== undefined && body.amapPlaceId !== null
          ? String(body.amapPlaceId)
          : null,
    };
    mockState.locations = [created, ...mockState.locations];
    mockState.locationSchedules[created.id] = [
      { weekday: 1, opensAt: "10:00", closesAt: "22:00" },
      { weekday: 2, opensAt: "10:00", closesAt: "22:00" },
      { weekday: 3, opensAt: "10:00", closesAt: "22:00" },
      { weekday: 4, opensAt: "10:00", closesAt: "22:00" },
      { weekday: 5, opensAt: "10:00", closesAt: "22:00" },
    ];
    return created;
  }
  if (method === "PATCH" && path.match(/^\/business\/locations\/[^/]+$/)) {
    const id = path.split("/")[3];
    mockState.locations = mockState.locations.map((l) => {
      if (l.id !== id) return l;
      return {
        ...l,
        name: body.name !== undefined ? String(body.name) : l.name,
        address: body.address !== undefined ? String(body.address) : l.address,
        timezone:
          body.timezone !== undefined ? String(body.timezone) : l.timezone,
        capacity:
          body.capacity !== undefined ? Number(body.capacity) : l.capacity,
        slotIntervalMinutes:
          body.slotIntervalMinutes !== undefined
            ? Number(body.slotIntervalMinutes)
            : l.slotIntervalMinutes,
        active: body.active !== undefined ? Boolean(body.active) : l.active,
        latitude:
          body.latitude !== undefined
            ? body.latitude === null
              ? null
              : Number(body.latitude)
            : l.latitude ?? null,
        longitude:
          body.longitude !== undefined
            ? body.longitude === null
              ? null
              : Number(body.longitude)
            : l.longitude ?? null,
        amapPlaceId:
          body.amapPlaceId !== undefined
            ? body.amapPlaceId === null
              ? null
              : String(body.amapPlaceId)
            : l.amapPlaceId ?? null,
      };
    });
    return mockState.locations.find((l) => l.id === id);
  }
  if (method === "POST" && path.match(/^\/business\/locations\/[^/]+\/archive$/)) {
    const id = path.split("/")[3];
    mockState.locations = mockState.locations.map((l) =>
      l.id === id ? { ...l, active: false } : l,
    );
    return mockState.locations.find((l) => l.id === id);
  }
  if (method === "GET" && path.match(/^\/business\/locations\/[^/]+\/schedules$/)) {
    const id = path.split("/")[3];
    return mockState.locationSchedules[id] ?? [];
  }
  if (method === "PUT" && path.match(/^\/business\/locations\/[^/]+\/schedules$/)) {
    const id = path.split("/")[3];
    const days = Array.isArray(body.days) ? body.days : [];
    mockState.locationSchedules[id] = days
      .filter(
        (day) =>
          day &&
          typeof day === "object" &&
          !(day as { closed?: boolean }).closed &&
          (day as { opensAt?: string }).opensAt &&
          (day as { closesAt?: string }).closesAt,
      )
      .map((day) => {
        const row = day as {
          weekday: number;
          opensAt: string;
          closesAt: string;
          capacity?: number;
        };
        return {
          weekday: Number(row.weekday),
          opensAt: String(row.opensAt).slice(0, 5),
          closesAt: String(row.closesAt).slice(0, 5),
          capacity: row.capacity,
        };
      });
    return mockState.locationSchedules[id];
  }

  return undefined;
};
