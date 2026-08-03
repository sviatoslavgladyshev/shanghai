import { AppearanceMenu } from "@/components/appearance-menu";

export default function OnboardingLayout({
  children,
}: Readonly<{ children: React.ReactNode }>) {
  return (
    <>
      {children}
      <AppearanceMenu variant="floating" />
    </>
  );
}
