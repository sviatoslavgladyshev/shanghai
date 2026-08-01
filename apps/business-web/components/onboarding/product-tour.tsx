"use client";

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { driver, type Driver } from "driver.js";
import "driver.js/dist/driver.css";
import { useRouter } from "next/navigation";
import {
  BarChart3,
  CalendarCheck2,
  Clock3,
  HelpCircle,
  Play,
  QrCode,
  Users,
} from "lucide-react";
import { Button } from "@/components/ui";
import { FormDialog } from "@/components/shared/form-dialog";
import { useBusiness } from "@/lib/business-context";
import { useLocale, useT } from "@/lib/i18n";
import {
  readBusinessPortalPrefs,
  writeBusinessPortalPrefs,
} from "@/lib/onboarding-prefs";

type TourStepDef = {
  element: string;
  titleKey: string;
  bodyKey: string;
  /** Navigate here first so the highlight target is mounted (e.g. Settings preview). */
  href?: string;
};

type WelcomeGate = "welcome" | "done";

const TOUR_RESUME_KEY = "ateno.productTour.resume";

const MAIN_TOUR: TourStepDef[] = [
  {
    element: "[data-tour='business-switcher']",
    titleKey: "help.steps.switcherTitle",
    bodyKey: "help.steps.switcherBody",
  },
  {
    element: "[data-tour='overview']",
    titleKey: "help.steps.overviewTitle",
    bodyKey: "help.steps.overviewBody",
  },
  {
    element: "[data-tour='bookings']",
    titleKey: "help.steps.bookingsTitle",
    bodyKey: "help.steps.bookingsBody",
  },
  {
    element: "[data-tour='scanner']",
    titleKey: "help.steps.scannerTitle",
    bodyKey: "help.steps.scannerBody",
  },
  {
    element: "[data-tour='services']",
    titleKey: "help.steps.servicesTitle",
    bodyKey: "help.steps.servicesBody",
  },
  {
    element: "[data-tour='settings']",
    titleKey: "help.steps.settingsTitle",
    bodyKey: "help.steps.settingsBody",
    href: "/settings?section=business",
  },
  {
    element: "[data-tour='app-preview']",
    titleKey: "help.steps.previewTitle",
    bodyKey: "help.steps.previewBody",
    href: "/settings?section=business",
  },
  {
    element: "[data-tour='notifications']",
    titleKey: "help.steps.notificationsTitle",
    bodyKey: "help.steps.notificationsBody",
  },
  {
    element: "[data-tour='help-menu']",
    titleKey: "help.steps.helpTitle",
    bodyKey: "help.steps.helpBody",
  },
];

const WELCOME_BENEFITS = [
  { icon: CalendarCheck2, textKey: "help.benefits.bookings" },
  { icon: QrCode, textKey: "help.benefits.scanner" },
  { icon: Users, textKey: "help.benefits.team" },
  { icon: BarChart3, textKey: "help.benefits.analytics" },
] as const;

async function waitForSelector(selector: string, timeoutMs = 8000) {
  const started = Date.now();
  while (Date.now() - started < timeoutMs) {
    const el = document.querySelector(selector);
    if (el instanceof HTMLElement) {
      const rect = el.getBoundingClientRect();
      if (rect.width > 0 || rect.height > 0 || el.offsetParent !== null) {
        return el;
      }
    }
    await new Promise((resolve) => window.setTimeout(resolve, 50));
  }
  return document.querySelector(selector);
}

function hrefMatchesCurrent(href: string) {
  try {
    const target = new URL(href, window.location.origin);
    if (
      target.pathname.replace(/\/$/, "") !==
      window.location.pathname.replace(/\/$/, "")
    ) {
      return false;
    }
    for (const [key, value] of target.searchParams.entries()) {
      if (new URLSearchParams(window.location.search).get(key) !== value) {
        return false;
      }
    }
    return true;
  } catch {
    return false;
  }
}

async function prepareTourStep(
  step: TourStepDef | undefined,
  navigate: (href: string) => void,
) {
  if (!step) return;
  if (step.href && !hrefMatchesCurrent(step.href)) {
    navigate(step.href);
  }
  const el = await waitForSelector(step.element);
  if (el instanceof HTMLElement) {
    el.scrollIntoView({
      block: "nearest",
      inline: "nearest",
      behavior: "instant",
    });
  }
  // Give Next.js time to commit the settings panel after client navigation.
  await new Promise((resolve) => window.setTimeout(resolve, 200));
}

function readResume(businessId: string): number | null {
  try {
    const raw = sessionStorage.getItem(TOUR_RESUME_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as { businessId?: string; step?: number };
    if (parsed.businessId !== businessId) return null;
    if (typeof parsed.step !== "number" || parsed.step < 0) return null;
    return parsed.step;
  } catch {
    return null;
  }
}

function writeResume(businessId: string, step: number) {
  try {
    sessionStorage.setItem(
      TOUR_RESUME_KEY,
      JSON.stringify({ businessId, step }),
    );
  } catch {
    /* ignore */
  }
}

function clearResume() {
  try {
    sessionStorage.removeItem(TOUR_RESUME_KEY);
  } catch {
    /* ignore */
  }
}

const TOUR_ICON_PREV =
  '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M19 12H5"/><path d="m12 19-7-7 7-7"/></svg>';
const TOUR_ICON_NEXT =
  '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 12h14"/><path d="m12 5 7 7-7 7"/></svg>';
const TOUR_ICON_DONE =
  '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M20 6 9 17l-5-5"/></svg>';

function needsWelcomeOffer(businessId: string) {
  const prefs = readBusinessPortalPrefs(businessId);
  return (
    !prefs.onboardingTourCompletedAt &&
    !prefs.onboardingTourSkippedAt &&
    !prefs.welcomeOfferDismissed
  );
}

export function ProductTourHost() {
  const businessId = useBusiness().activeBusinessId;
  const router = useRouter();
  const t = useT();
  const { locale } = useLocale();
  const [gate, setGate] = useState<WelcomeGate>(() =>
    businessId && needsWelcomeOffer(businessId) ? "welcome" : "done",
  );
  const [helpOpen, setHelpOpen] = useState(false);
  const [running, setRunning] = useState(false);
  const tourRef = useRef<Driver | null>(null);
  const advancingRef = useRef(false);
  const suppressPersistRef = useRef(false);

  const tourChrome = useMemo(
    () => ({
      nextBtnText: `<span class="ateno-driver-btn-label">${t("common.next")}${TOUR_ICON_NEXT}</span>`,
      prevBtnText: `<span class="ateno-driver-btn-label">${TOUR_ICON_PREV}${t("common.back")}</span>`,
      doneBtnText: `<span class="ateno-driver-btn-label">${TOUR_ICON_DONE}${t("common.done")}</span>`,
      progressText: t("help.progress"),
    }),
    [t, locale],
  );

  useEffect(() => {
    if (!businessId) {
      setGate("done");
      return;
    }
    setGate(needsWelcomeOffer(businessId) ? "welcome" : "done");
  }, [businessId]);

  useEffect(() => {
    if (!helpOpen) return;
    const onPointer = (event: MouseEvent) => {
      const target = event.target as HTMLElement | null;
      if (target?.closest("[data-tour='help-menu']")) return;
      setHelpOpen(false);
    };
    window.addEventListener("mousedown", onPointer);
    return () => window.removeEventListener("mousedown", onPointer);
  }, [helpOpen]);

  const releaseGate = useCallback(() => setGate("done"), []);

  const stopTour = useCallback(
    (mode: "complete" | "skip" | "silent") => {
      const active = tourRef.current;
      tourRef.current = null;
      advancingRef.current = false;
      setRunning(false);
      if (mode !== "silent") clearResume();
      // Public driver.destroy() skips onDestroyStarted (calls internal destroy(false)).
      suppressPersistRef.current = true;
      if (active) {
        try {
          active.destroy();
        } catch {
          /* already destroyed */
        }
      }
      suppressPersistRef.current = false;
      if (!businessId || mode === "silent") return;
      if (mode === "complete") {
        writeBusinessPortalPrefs(businessId, {
          onboardingTourCompletedAt: new Date().toISOString(),
          welcomeOfferDismissed: true,
        });
      } else if (mode === "skip") {
        writeBusinessPortalPrefs(businessId, {
          onboardingTourSkippedAt: new Date().toISOString(),
          welcomeOfferDismissed: true,
        });
      }
    },
    [businessId],
  );

  const startTourAt = useCallback(
    (startIndex: number) => {
      if (!businessId || running) return;
      setHelpOpen(false);
      releaseGate();
      setRunning(true);

      window.requestAnimationFrame(() => {
        window.setTimeout(() => {
          const navigate = (href: string) => router.replace(href);
          const steps = MAIN_TOUR.filter(
            (step) =>
              Boolean(step.href) || Boolean(document.querySelector(step.element)),
          );

          if (!steps.length) {
            setRunning(false);
            return;
          }

          const safeIndex = Math.min(
            Math.max(startIndex, 0),
            Math.max(steps.length - 1, 0),
          );

          const goTo = async (index: number) => {
            if (advancingRef.current) return;
            advancingRef.current = true;
            try {
              const step = steps[index];
              writeResume(businessId, index);
              await prepareTourStep(step, navigate);
              const active = tourRef.current;
              if (!active) return;
              active.refresh();
              active.drive(index);
            } finally {
              advancingRef.current = false;
            }
          };

          const tour = driver({
            showProgress: true,
            animate: !window.matchMedia("(prefers-reduced-motion: reduce)")
              .matches,
            allowClose: true,
            overlayOpacity: 0.55,
            stagePadding: 8,
            stageRadius: 12,
            popoverClass: "ateno-driver-popover",
            nextBtnText: tourChrome.nextBtnText,
            prevBtnText: tourChrome.prevBtnText,
            doneBtnText: tourChrome.doneBtnText,
            progressText: tourChrome.progressText,
            onNextClick: (_element, _step, { driver: active }) => {
              const current = active.getActiveIndex() ?? 0;
              if (current >= steps.length - 1) {
                stopTour("complete");
                return;
              }
              void goTo(current + 1);
            },
            onPrevClick: (_element, _step, { driver: active }) => {
              const current = active.getActiveIndex() ?? 0;
              if (current <= 0) return;
              void goTo(current - 1);
            },
            onCloseClick: () => {
              stopTour("skip");
            },
            onHighlightStarted: (element) => {
              if (element instanceof HTMLElement) {
                element.scrollIntoView({
                  block: "nearest",
                  inline: "nearest",
                  behavior: "instant",
                });
              }
            },
            onDestroyStarted: (_element, _step, { driver: active }) => {
              // Soft destroy paths (overlay/ESC) land here. Force real teardown.
              if (suppressPersistRef.current) return;
              const finished = !active.hasNextStep();
              stopTour(finished ? "complete" : "skip");
            },
            steps: steps.map((step) => ({
              element: step.element,
              popover: {
                title: t(step.titleKey),
                description: t(step.bodyKey),
                side: step.element.includes("app-preview")
                  ? ("left" as const)
                  : ("right" as const),
                align: "start" as const,
              },
            })),
          });

          tourRef.current = tour;
          void goTo(safeIndex);
        }, 80);
      });
    },
    [businessId, releaseGate, router, running, stopTour, t, tourChrome],
  );

  const startTour = useCallback(() => {
    clearResume();
    startTourAt(0);
  }, [startTourAt]);

  // If a mid-tour navigation remounted this host, resume the saved step.
  useEffect(() => {
    if (!businessId || running || tourRef.current) return;
    const resumeAt = readResume(businessId);
    if (resumeAt == null) return;
    startTourAt(resumeAt);
  }, [businessId, running, startTourAt]);

  useEffect(() => {
    return () => {
      // Soft cleanup on remount — keep resume index so we can continue.
      if (tourRef.current) {
        suppressPersistRef.current = true;
        try {
          tourRef.current.destroy();
        } catch {
          /* ignore */
        }
        tourRef.current = null;
      }
    };
  }, []);

  const skipWelcome = () => {
    releaseGate();
    clearResume();
    if (businessId) {
      writeBusinessPortalPrefs(businessId, {
        welcomeOfferDismissed: true,
        onboardingTourSkippedAt: new Date().toISOString(),
      });
    }
  };

  const welcomeOpen = gate === "welcome";

  return (
    <>
      <div className="relative" data-tour="help-menu">
        <Button
          type="button"
          variant="ghost"
          size="icon"
          className="h-9 w-9"
          aria-label={t("help.title")}
          aria-expanded={helpOpen}
          onClick={() => setHelpOpen((value) => !value)}
        >
          <HelpCircle className="h-4 w-4" />
        </Button>
        {helpOpen ? (
          <div className="absolute right-0 top-full z-40 mt-2 w-64 overflow-hidden rounded-xl border border-border bg-card p-1 shadow-lg">
            <button
              type="button"
              className="flex w-full items-center gap-2 rounded-lg px-3 py-2 text-left text-sm hover:bg-muted"
              onClick={() => {
                setHelpOpen(false);
                router.push("/overview");
              }}
            >
              {t("help.continueSetup")}
            </button>
            <button
              type="button"
              className="flex w-full items-center gap-2 rounded-lg px-3 py-2 text-left text-sm hover:bg-muted"
              onClick={startTour}
            >
              <Play className="h-3.5 w-3.5" aria-hidden />
              {t("help.tour")}
            </button>
          </div>
        ) : null}
      </div>

      <FormDialog
        open={welcomeOpen}
        onClose={skipWelcome}
        title={t("help.welcomeTitle")}
        description={t("help.welcomeBody")}
        size="md"
        footer={
          <>
            <Button
              type="button"
              variant="outline"
              className="h-10 w-auto gap-2"
              onClick={skipWelcome}
            >
              <Clock3 className="h-4 w-4" aria-hidden />
              {t("help.later")}
            </Button>
            <Button type="button" className="h-10 w-auto gap-2" onClick={startTour}>
              <Play className="h-4 w-4" aria-hidden />
              {t("help.startTour")}
            </Button>
          </>
        }
      >
        <div className="flex flex-col gap-8">
          <p className="m-0 text-sm leading-relaxed text-muted-foreground">
            {t("help.welcomeIntro")}
          </p>
          <ul className="m-0 flex list-none flex-col gap-3 p-0">
            {WELCOME_BENEFITS.map(({ icon: Icon, textKey }) => (
              <li
                key={textKey}
                className="flex items-center gap-3.5 rounded-2xl border border-border bg-muted/35 px-4 py-3.5"
              >
                <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl border border-border bg-card">
                  <Icon
                    className="h-5 w-5 text-foreground"
                    strokeWidth={1.75}
                    aria-hidden
                  />
                </span>
                <span className="text-sm leading-snug text-foreground">
                  {t(textKey)}
                </span>
              </li>
            ))}
          </ul>
        </div>
      </FormDialog>
    </>
  );
}
