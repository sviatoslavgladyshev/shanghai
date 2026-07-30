"use client";

import { useCallback, useEffect, useState } from "react";
import { driver } from "driver.js";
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
import { useT } from "@/lib/i18n";
import {
  readBusinessPortalPrefs,
  writeBusinessPortalPrefs,
} from "@/lib/onboarding-prefs";

type TourStepDef = {
  element: string;
  title: string;
  description: string;
};

type WelcomeGate = "welcome" | "done";

const MAIN_TOUR: TourStepDef[] = [
  {
    element: "[data-tour='business-switcher']",
    title: "Рабочее пространство",
    description: "Здесь можно переключаться между доступными бизнесами.",
  },
  {
    element: "[data-tour='overview']",
    title: "Обзор",
    description: "Главная сводка бронирований, сообщений и задач.",
  },
  {
    element: "[data-tour='bookings']",
    title: "Бронирования",
    description: "Управляйте бронированиями и отмечайте прибытие гостей.",
  },
  {
    element: "[data-tour='scanner']",
    title: "Сканер",
    description: "Сканируйте QR-коды бронирований и купонов.",
  },
  {
    element: "[data-tour='services']",
    title: "Бизнес-настройки",
    description: "Настройте услуги, каталог, купоны и локации.",
  },
  {
    element: "[data-tour='notifications']",
    title: "Уведомления",
    description: "Здесь появляются события, требующие внимания.",
  },
  {
    element: "[data-tour='help-menu']",
    title: "Справка",
    description: "Тур и справку можно открыть снова отсюда.",
  },
];

const WELCOME_BENEFITS = [
  {
    icon: CalendarCheck2,
    text: "Бронирования под контролем — меньше пропусков и пустых слотов",
  },
  {
    icon: QrCode,
    text: "Быстрый QR-сканер для check-in и купонов у входа",
  },
  {
    icon: Users,
    text: "Клиенты и команда в одном месте — все видят одно и то же",
  },
  {
    icon: BarChart3,
    text: "Аналитика, чтобы понимать, что реально приносит гостей",
  },
] as const;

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
  const [gate, setGate] = useState<WelcomeGate>(() =>
    businessId && needsWelcomeOffer(businessId) ? "welcome" : "done",
  );
  const [helpOpen, setHelpOpen] = useState(false);
  const [running, setRunning] = useState(false);

  useEffect(() => {
    if (!businessId) {
      setGate("done");
      return;
    }
    // Welcome is a post-setup product tour — dim the live dashboard, do not blank it.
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

  const startTour = useCallback(() => {
    if (!businessId || running) return;
    setHelpOpen(false);
    releaseGate();
    setRunning(true);

    // Let the shell paint under the gate before highlighting elements.
    window.requestAnimationFrame(() => {
      window.setTimeout(() => {
        const steps = MAIN_TOUR.filter((step) =>
          Boolean(document.querySelector(step.element)),
        ).map((step) => ({
          element: step.element,
          popover: {
            title: step.title,
            description: step.description,
            side: "right" as const,
            align: "start" as const,
          },
        }));

        if (!steps.length) {
          setRunning(false);
          return;
        }

        const tour = driver({
          showProgress: true,
          animate: !window.matchMedia("(prefers-reduced-motion: reduce)").matches,
          allowClose: true,
          overlayOpacity: 0.55,
          stagePadding: 8,
          stageRadius: 12,
          popoverClass: "ateno-driver-popover",
          nextBtnText: `<span class="ateno-driver-btn-label">Далее${TOUR_ICON_NEXT}</span>`,
          prevBtnText: `<span class="ateno-driver-btn-label">${TOUR_ICON_PREV}Назад</span>`,
          doneBtnText: `<span class="ateno-driver-btn-label">${TOUR_ICON_DONE}Готово</span>`,
          progressText: "Шаг {{current}} из {{total}}",
          onDestroyStarted: () => {
            if (!tour.hasNextStep()) {
              writeBusinessPortalPrefs(businessId, {
                onboardingTourCompletedAt: new Date().toISOString(),
                welcomeOfferDismissed: true,
              });
            } else {
              writeBusinessPortalPrefs(businessId, {
                onboardingTourSkippedAt: new Date().toISOString(),
                welcomeOfferDismissed: true,
              });
            }
            tour.destroy();
            setRunning(false);
          },
          steps,
        });
        tour.drive();
      }, 80);
    });
  }, [businessId, releaseGate, running]);

  const skipWelcome = () => {
    releaseGate();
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
            {WELCOME_BENEFITS.map(({ icon: Icon, text }) => (
              <li
                key={text}
                className="flex items-center gap-3.5 rounded-2xl border border-border bg-muted/35 px-4 py-3.5"
              >
                <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl border border-border bg-card">
                  <Icon
                    className="h-5 w-5 text-foreground"
                    strokeWidth={1.75}
                    aria-hidden
                  />
                </span>
                <span className="text-sm leading-snug text-foreground">{text}</span>
              </li>
            ))}
          </ul>
        </div>
      </FormDialog>
    </>
  );
}
