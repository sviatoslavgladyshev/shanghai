"use client";

import { Badge } from "@/components/ui";
import { useT } from "@/lib/i18n";

export function ImportedFieldBadge({ visible }: { visible: boolean }) {
  const t = useT();
  if (!visible) return null;
  return <Badge className="ml-2 align-middle">{t("onboarding.import.importedBadge")}</Badge>;
}
