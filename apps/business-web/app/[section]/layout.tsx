const sections = [
  "overview", "calendar", "bookings", "messages", "services", "staff",
  "availability", "coupons", "customers", "notifications", "analytics",
  "locations", "settings",
];

export function generateStaticParams() {
  return sections.map((section) => ({ section }));
}

export default function SectionLayout({ children }: { children: React.ReactNode }) {
  return children;
}
