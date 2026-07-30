/** Split a provider full name into first + remaining last name parts. */
export function splitPersonName(fullName: string): {
  firstName: string;
  lastName: string;
} {
  const parts = fullName.trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return { firstName: "", lastName: "" };
  if (parts.length === 1) return { firstName: parts[0]!, lastName: "" };
  return {
    firstName: parts[0]!,
    lastName: parts.slice(1).join(" "),
  };
}

/** Names invented from email / Cognito usernames — ask again in onboarding. */
export function isPlaceholderDisplayName(
  value: string | null | undefined,
  email?: string | null,
): boolean {
  const v = (value ?? "").trim();
  if (!v) return true;
  if (
    /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v)
  ) {
    return true;
  }
  if (v.includes("@")) return true;
  const emailLocal = email?.includes("@")
    ? email.split("@")[0]?.trim().toLowerCase()
    : "";
  if (emailLocal && v.toLowerCase() === emailLocal) return true;
  if (/^[a-z0-9]{8,14}$/.test(v) && /\d/.test(v)) return true;
  return false;
}

/** Owner onboarding needs both a real first name (display) and a last name. */
export function needsOwnerPersonName(parts: {
  displayName?: string | null;
  lastName?: string | null;
  email?: string | null;
}): boolean {
  if (isPlaceholderDisplayName(parts.displayName, parts.email)) return true;
  if (!(parts.lastName ?? "").trim()) return true;
  return false;
}
