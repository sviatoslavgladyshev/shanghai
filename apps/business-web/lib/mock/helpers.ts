export function pathOnly(input: string) {
  try {
    if (input.startsWith("http")) return new URL(input).pathname;
  } catch {
    /* ignore */
  }
  return input;
}

export function apiPath(input: string) {
  const pathname = pathOnly(input);
  const marker = "/api/v1";
  const idx = pathname.indexOf(marker);
  return idx >= 0 ? pathname.slice(idx + marker.length) : pathname;
}

export function parseBody(init?: RequestInit): Record<string, unknown> {
  if (!init?.body || typeof init.body !== "string") return {};
  try {
    return JSON.parse(init.body) as Record<string, unknown>;
  } catch {
    return {};
  }
}

export function queryParams(input: string) {
  try {
    const url = input.startsWith("http")
      ? new URL(input)
      : new URL(input, "https://preview.local");
    return url.searchParams;
  } catch {
    return new URLSearchParams();
  }
}

export type MockHandlerContext = {
  method: string;
  path: string;
  params: URLSearchParams;
  body: Record<string, unknown>;
  businessId: string;
};

/** Return a response, or `undefined` when this handler does not match. */
export type MockHandler = (ctx: MockHandlerContext) => unknown | undefined;
