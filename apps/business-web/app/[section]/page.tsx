import { SECTION_IDS } from "@/lib/page-titles";
import { SectionClient } from "./section-client";

export function generateStaticParams() {
  return SECTION_IDS.map((section) => ({ section }));
}

export default function DashboardSectionPage() {
  return <SectionClient />;
}
