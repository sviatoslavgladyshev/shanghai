import { DashboardShell } from "@/components/dashboard-shell";

export default function SectionLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return <DashboardShell>{children}</DashboardShell>;
}
