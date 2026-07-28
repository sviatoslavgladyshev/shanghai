import type { MockHandler } from "../helpers";
import { mockState } from "../state";

export const handleLocations: MockHandler = ({
  method,
  path,
  params,
  body,
  businessId,
}) => {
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
