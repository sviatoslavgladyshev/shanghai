export function apiBaseUrl(): string {
  return (
    process.env.NEXT_PUBLIC_API_BASE_URL?.replace(/\/$/, "") ||
    "https://d25ignn68vj6do.cloudfront.net/api/v1"
  );
}

export async function fetchPublicJson<T>(path: string): Promise<T | null> {
  const url = `${apiBaseUrl()}${path.startsWith("/") ? path : `/${path}`}`;
  try {
    const response = await fetch(url, {
      next: { revalidate: 30 },
      headers: { accept: "application/json" },
    });
    if (!response.ok) return null;
    const body = (await response.json()) as { data?: T };
    return body.data ?? null;
  } catch {
    return null;
  }
}
