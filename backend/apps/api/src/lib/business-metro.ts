/** Strip the common AMap suffix so UI can show e.g. `南京东路` instead of `南京东路地铁站`. */
export function formatMetroStationName(name: string): string {
  const trimmed = name.trim();
  if (!trimmed) return "";
  const withoutSuffix = trimmed.replace(/地铁站$/u, "").trim();
  return withoutSuffix.length > 0 ? withoutSuffix : trimmed;
}

/**
 * Resolve the nearest subway station label for business coordinates.
 * Returns null when AMap is unavailable or no station is nearby — callers
 * should not fail the parent write because of metro lookup.
 */
export async function resolveNearestMetroName(
  latitude: number,
  longitude: number,
): Promise<string | null> {
  if (!Number.isFinite(latitude) || !Number.isFinite(longitude)) return null;
  try {
    const { amapProvider } = await import("../providers/amap.js");
    const hit = await amapProvider.nearestMetro({ latitude, longitude });
    if (!hit?.name) return null;
    return formatMetroStationName(hit.name) || null;
  } catch {
    return null;
  }
}
