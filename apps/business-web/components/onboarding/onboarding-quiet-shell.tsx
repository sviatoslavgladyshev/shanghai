/** Calm empty frame for onboarding — never the global AppBootLoader. */
export function OnboardingQuietShell() {
  return <main className="min-h-svh bg-background" aria-busy="true" />;
}
