import { TEA_HOUSE_ID } from "../fixtures";
import type { MockHandler } from "../helpers";
import { mockState } from "../state";

export const handleCatalog: MockHandler = ({ method, path, body, businessId }) => {
  if (
    method === "GET" &&
    path.startsWith(`/businesses/${businessId}/catalogs`)
  ) {
    return mockState.catalogs.filter(
      (c) =>
        c.business_id === businessId ||
        c.business_id === TEA_HOUSE_ID ||
        !c.business_id,
    );
  }

  if (method === "GET" && path === "/business/catalog-capabilities") {
    return {
      aiEnabled: false,
      modes: ["manual"],
      kinds: ["MENU", "PRODUCTS", "TREATMENTS", "SERVICES_LIST", "CUSTOM"],
    };
  }
  if (method === "GET" && path.startsWith("/business/catalogs")) {
    return mockState.catalogs;
  }
  if (method === "POST" && path === "/business/catalogs") {
    const created = {
      id: `a1000000-0000-4000-8000-${Date.now()}`,
      business_id: businessId,
      kind: String(body.kind ?? "MENU"),
      title: (body.title as Record<string, string>) ?? {
        ru: "Новый каталог",
        en: "New catalog",
      },
      description: { ru: "" },
      status: "DRAFT",
      photos: [],
      sections: [],
    };
    mockState.catalogs = [created, ...mockState.catalogs];
    return created;
  }
  if (method === "PATCH" && path.match(/^\/business\/catalogs\/[^/]+$/)) {
    const id = path.split("/")[3];
    mockState.catalogs = mockState.catalogs.map((c) =>
      c.id === id
        ? {
            ...c,
            status: body.status !== undefined ? String(body.status) : c.status,
            title: (body.title as Record<string, string>) ?? c.title,
          }
        : c,
    );
    return mockState.catalogs.find((c) => c.id === id);
  }
  if (method === "POST" && path.match(/^\/business\/catalogs\/[^/]+\/sections$/)) {
    const catalogId = path.split("/")[3];
    const section = {
      id: `a2000000-0000-4000-8000-${Date.now()}`,
      title: (body.title as Record<string, string>) ?? { ru: "Секция" },
      items: [] as Array<Record<string, unknown>>,
    };
    mockState.catalogs = mockState.catalogs.map((c) => {
      if (c.id !== catalogId) return c;
      const sections = Array.isArray(c.sections) ? c.sections : [];
      return { ...c, sections: [...sections, section] };
    });
    return section;
  }
  if (method === "DELETE" && path.match(/^\/business\/catalog-sections\/[^/]+$/)) {
    const sectionId = path.split("/")[3];
    mockState.catalogs = mockState.catalogs.map((c) => ({
      ...c,
      sections: Array.isArray(c.sections)
        ? (c.sections as Array<Record<string, unknown>>).filter(
            (s) => s.id !== sectionId,
          )
        : [],
    }));
    return { id: sectionId, deleted: true };
  }
  if (
    method === "POST" &&
    path.match(/^\/business\/catalog-sections\/[^/]+\/items$/)
  ) {
    const sectionId = path.split("/")[3];
    const item = {
      id: `a3000000-0000-4000-8000-${Date.now()}`,
      title: (body.title as Record<string, string>) ?? { ru: "Позиция" },
      price_minor:
        body.priceMinor !== undefined
          ? body.priceMinor
          : (body.price_minor ?? 0),
      currency: String(body.currency ?? "CNY"),
      is_available: true,
    };
    mockState.catalogs = mockState.catalogs.map((c) => ({
      ...c,
      sections: Array.isArray(c.sections)
        ? (c.sections as Array<Record<string, unknown>>).map((s) => {
            if (s.id !== sectionId) return s;
            const items = Array.isArray(s.items) ? s.items : [];
            return { ...s, items: [...items, item] };
          })
        : [],
    }));
    return item;
  }
  if (method === "DELETE" && path.match(/^\/business\/catalog-items\/[^/]+$/)) {
    const itemId = path.split("/")[3];
    mockState.catalogs = mockState.catalogs.map((c) => ({
      ...c,
      sections: Array.isArray(c.sections)
        ? (c.sections as Array<Record<string, unknown>>).map((s) => ({
            ...s,
            items: Array.isArray(s.items)
              ? (s.items as Array<Record<string, unknown>>).filter(
                  (item) => item.id !== itemId,
                )
              : [],
          }))
        : [],
    }));
    return { id: itemId, deleted: true };
  }
  if (method === "POST" && path.includes("/analyze")) {
    return { summary: { sections: 1, items: 1 } };
  }
  if (method === "POST" && path.includes("/publish")) {
    return { summary: { sections: 1, items: 1 } };
  }
  if (method === "POST" && path === "/uploads") {
    return { key: "preview-upload", url: "https://example.invalid/upload" };
  }
  if (method === "POST" && path === "/uploads/complete") {
    return { id: "upload-preview-1" };
  }

  return undefined;
};
