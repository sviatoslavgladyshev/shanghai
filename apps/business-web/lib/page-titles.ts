/** Section ids for static export routes. Titles come from i18n `pages.*.title`. */
export const SECTION_IDS = [
  "overview",
  "calendar",
  "bookings",
  "scan",
  "messages",
  "catalog",
  "services",
  "staff",
  "availability",
  "coupons",
  "posts",
  "customers",
  "notifications",
  "analytics",
  "locations",
  "settings",
] as const;

/** @deprecated Prefer `useT()` with `pages.*.title` — kept for gradual migration. */
export const PAGE_TITLES: Record<string, string> = {
  overview: "Overview",
  calendar: "Calendar",
  bookings: "Bookings",
  scan: "Scanner",
  messages: "Messages",
  catalog: "Catalog",
  services: "Services",
  staff: "Staff",
  availability: "Availability",
  coupons: "Coupons",
  posts: "Posts",
  customers: "Customers",
  notifications: "Notifications",
  analytics: "Analytics",
  locations: "Locations",
  settings: "Settings",
};
