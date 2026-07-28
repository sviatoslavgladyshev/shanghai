"use client";

import { useCallback, useEffect, useState } from "react";
import { driver } from "driver.js";
import "driver.js/dist/driver.css";
import { useRouter } from "next/navigation";
import { HelpCircle, Play } from "lucide-react";
import { Button } from "@/components/ui";
import { FormDialog } from "@/components/shared/form-dialog";
import { useBusiness } from "@/lib/business-context";
import {
  readBusinessPortalPrefs,
  writeBusinessPortalPrefs,
} from "@/lib/onboarding-prefs";

type TourStepDef = {
  element: string;
  title: string;
  description: string;
};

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

export function ProductTourHost() {
  const businessId = useBusiness().activeBusinessId;
  const router = useRouter();
  const [welcomeOpen, setWelcomeOpen] = useState(false);
  const [helpOpen, setHelpOpen] = useState(false);
  const [running, setRunning] = useState(false);

  useEffect(() => {
    if (!businessId) return;
    const prefs = readBusinessPortalPrefs(businessId);
    if (
      !prefs.onboardingTourCompletedAt &&
      !prefs.onboardingTourSkippedAt &&
      !prefs.welcomeOfferDismissed
    ) {
      const timer = window.setTimeout(() => setWelcomeOpen(true), 900);
      return () => window.clearTimeout(timer);
    }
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

  const startTour = useCallback(() => {
    if (!businessId || running) return;
    setWelcomeOpen(false);
    setHelpOpen(false);
    setRunning(true);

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
      overlayOpacity: 0.45,
      stagePadding: 8,
      stageRadius: 12,
      popoverClass: "ateno-driver-popover",
      nextBtnText: "Далее",
      prevBtnText: "Назад",
      doneBtnText: "Готово",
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
  }, [businessId, running]);

  const skipWelcome = () => {
    setWelcomeOpen(false);
    if (businessId) {
      writeBusinessPortalPrefs(businessId, {
        welcomeOfferDismissed: true,
        onboardingTourSkippedAt: new Date().toISOString(),
      });
    }
  };

  return (
    <>
      <div className="relative" data-tour="help-menu">
        <Button
          type="button"
          variant="ghost"
          size="icon"
          className="h-9 w-9"
          aria-label="Справка"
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
              Продолжить настройку
            </button>
            <button
              type="button"
              className="flex w-full items-center gap-2 rounded-lg px-3 py-2 text-left text-sm hover:bg-muted"
              onClick={startTour}
            >
              <Play className="h-3.5 w-3.5" aria-hidden />
              Обзор интерфейса
            </button>
          </div>
        ) : null}
      </div>

      <FormDialog
        open={welcomeOpen}
        onClose={skipWelcome}
        title="Добро пожаловать в Ateno Business"
        description="Покажем основные возможности за пару минут."
        footer={
          <>
            <Button
              type="button"
              variant="outline"
              className="h-10 w-auto"
              onClick={skipWelcome}
            >
              Позже
            </Button>
            <Button type="button" className="h-10 w-auto" onClick={startTour}>
              Начать обзор
            </Button>
          </>
        }
      >
        <p className="m-0 text-sm text-muted-foreground">
          Короткий тур по обзору, бронированиям, сканеру и настройкам бизнеса.
        </p>
      </FormDialog>
    </>
  );
}
