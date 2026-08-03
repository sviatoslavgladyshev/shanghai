/**
 * Onboarding navigations must not flash the global AppBootLoader.
 * Keep a calm empty shell while the segment resolves.
 */
export default function OnboardingLoading() {
  return <main className="min-h-svh bg-background" />;
}
