import type { MockHandler } from "../helpers";
import { mockState } from "../state";

export const handleServices: MockHandler = ({
  method,
  path,
  params,
  body,
  businessId,
}) => {
  if (method === "GET" && path === `/businesses/${businessId}/services`) {
    return mockState.services;
  }

  if (method === "GET" && path === "/business/services") {
    const includeInactive = params.get("includeInactive") === "true";
    return includeInactive
      ? mockState.services
      : mockState.services.filter((s) => s.active);
  }
  if (method === "POST" && path === "/business/services") {
    const created = {
      id: `30000000-0000-4000-8000-${Date.now()}`,
      businessId,
      name:
        typeof body.name === "string"
          ? { ru: body.name, en: body.name }
          : (body.name as Record<string, string>) ?? { ru: "Услуга" },
      description:
        typeof body.description === "string"
          ? { ru: body.description }
          : (body.description as Record<string, string>) ?? {},
      durationMinutes: Number(body.durationMinutes ?? 60),
      priceMinor: Number(body.priceMinor ?? 0),
      currency: String(body.currency ?? "CNY"),
      active: body.active !== false,
      locationIds: Array.isArray(body.locationIds)
        ? (body.locationIds as string[])
        : [],
      maximumParticipants: Number(body.maximumParticipants ?? 1),
      bufferBeforeMinutes: Number(body.bufferBeforeMinutes ?? 0),
      bufferAfterMinutes: Number(body.bufferAfterMinutes ?? 0),
    };
    mockState.services = [created, ...mockState.services];
    return created;
  }
  if (method === "PATCH" && path.match(/^\/business\/services\/[^/]+$/)) {
    const id = path.split("/")[3];
    mockState.services = mockState.services.map((s) => {
      if (s.id !== id) return s;
      return {
        ...s,
        name:
          body.name === undefined
            ? s.name
            : typeof body.name === "string"
              ? { ru: body.name, en: body.name }
              : (body.name as Record<string, string>),
        description:
          body.description === undefined
            ? s.description
            : typeof body.description === "string"
              ? { ru: body.description }
              : (body.description as Record<string, string>),
        durationMinutes:
          body.durationMinutes !== undefined
            ? Number(body.durationMinutes)
            : s.durationMinutes,
        priceMinor:
          body.priceMinor !== undefined
            ? Number(body.priceMinor)
            : s.priceMinor,
        currency:
          body.currency !== undefined ? String(body.currency) : s.currency,
        active: body.active !== undefined ? Boolean(body.active) : s.active,
        locationIds: Array.isArray(body.locationIds)
          ? (body.locationIds as string[])
          : s.locationIds,
        maximumParticipants:
          body.maximumParticipants !== undefined
            ? Number(body.maximumParticipants)
            : s.maximumParticipants,
        bufferBeforeMinutes:
          body.bufferBeforeMinutes !== undefined
            ? Number(body.bufferBeforeMinutes)
            : s.bufferBeforeMinutes,
        bufferAfterMinutes:
          body.bufferAfterMinutes !== undefined
            ? Number(body.bufferAfterMinutes)
            : s.bufferAfterMinutes,
      };
    });
    return mockState.services.find((s) => s.id === id);
  }
  if (method === "POST" && path.match(/^\/business\/services\/[^/]+\/archive$/)) {
    const id = path.split("/")[3];
    mockState.services = mockState.services.map((s) =>
      s.id === id ? { ...s, active: false } : s,
    );
    return mockState.services.find((s) => s.id === id);
  }

  return undefined;
};
