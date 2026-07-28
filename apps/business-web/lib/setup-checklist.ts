"use client";

import { useMemo } from "react";
import { useQuery } from "@tanstack/react-query";
import { apiFetch } from "@/lib/api";
import { useBusiness } from "@/lib/business-context";
import { useT } from "@/lib/i18n";

export type SetupStepId =
  | "location"
  | "hours"
  | "service"
  | "availability"
  | "catalog"
  | "booking"
  | "team"
  | "coupon"
  | "profileDetails";

export type SetupStep = {
  id: SetupStepId;
  title: string;
  description: string;
  href: string;
  actionLabel: string;
  required: boolean;
  done: boolean;
};

type LocationRow = { id: string; active?: boolean };
type ServiceRow = { id: string; active?: boolean };
type ScheduleRow = { id: string };
type CatalogRow = { id: string };
type CouponRow = { id: string };
type BookingRow = { id: string };
type MemberRow = { userSub?: string; id?: string };
type BusinessProfile = {
  address?: string | null;
  phone?: string | null;
  description?: string | null;
  trialStartedAt?: string | null;
  trialEndsAt?: string | null;
  onboardingRequiredCompletedAt?: string | null;
};

export function useSetupChecklist(enabled: boolean) {
  const t = useT();
  const businessId = useBusiness().activeBusinessId;

  const profile = useQuery({
    queryKey: ["business", businessId, "profile", "setup"],
    queryFn: () => apiFetch<BusinessProfile>(`/businesses/${businessId}`),
    enabled: enabled && !!businessId,
  });

  const locations = useQuery({
    queryKey: ["business", businessId, "locations", "setup"],
    queryFn: () =>
      apiFetch<LocationRow[]>(
        `/business/locations?businessId=${businessId}&includeInactive=true`,
      ),
    enabled: enabled && !!businessId,
  });

  const services = useQuery({
    queryKey: ["business", businessId, "services", "setup"],
    queryFn: () =>
      apiFetch<ServiceRow[]>(
        `/business/services?businessId=${businessId}&includeInactive=true`,
      ),
    enabled: enabled && !!businessId,
  });

  const firstLocationId = locations.data?.[0]?.id;
  const schedules = useQuery({
    queryKey: ["business", businessId, "schedules", firstLocationId, "setup"],
    queryFn: () =>
      apiFetch<ScheduleRow[]>(
        `/business/locations/${firstLocationId}/schedules?businessId=${businessId}`,
      ),
    enabled: enabled && !!businessId && !!firstLocationId,
  });

  const catalogs = useQuery({
    queryKey: ["business", businessId, "catalogs", "setup"],
    queryFn: () =>
      apiFetch<CatalogRow[]>(
        `/businesses/${businessId}/catalogs?includeDraft=true`,
      ),
    enabled: enabled && !!businessId,
  });

  const bookings = useQuery({
    queryKey: ["business", businessId, "bookings", "setup"],
    queryFn: () =>
      apiFetch<BookingRow[]>(`/business/bookings?businessId=${businessId}`),
    enabled: enabled && !!businessId,
  });

  const members = useQuery({
    queryKey: ["business", businessId, "members", "setup"],
    queryFn: () =>
      apiFetch<MemberRow[]>(`/businesses/${businessId}/members`),
    enabled: enabled && !!businessId,
  });

  const coupons = useQuery({
    queryKey: ["business", businessId, "coupons", "setup"],
    queryFn: () =>
      apiFetch<CouponRow[]>(`/business/coupons?businessId=${businessId}`),
    enabled: enabled && !!businessId,
  });

  const isLoading =
    profile.isLoading ||
    locations.isLoading ||
    services.isLoading ||
    catalogs.isLoading ||
    bookings.isLoading;

  const steps = useMemo<SetupStep[]>(() => {
    const hasLocation = (locations.data ?? []).length > 0;
    const hasHours = (schedules.data ?? []).length > 0;
    const hasService = (services.data ?? []).some((row) => row.active !== false);
    const hasAvailability = hasLocation && hasService && hasHours;
    const hasCatalog = (catalogs.data ?? []).length > 0;
    const hasBooking = (bookings.data ?? []).length > 0;
    const hasTeam = (members.data ?? []).length > 1;
    const hasCoupon = (coupons.data ?? []).length > 0;
    const hasProfileDetails = Boolean(
      profile.data?.address?.trim() &&
        profile.data?.phone?.trim() &&
        profile.data?.description?.trim(),
    );

    return [
      {
        id: "profileDetails",
        title: t("pages.settings.business"),
        description: t("setup.body"),
        href: "/settings",
        actionLabel: t("pages.settings.business"),
        required: false,
        done: hasProfileDetails,
      },
      {
        id: "location",
        title: t("pages.locations.title"),
        description: t("pages.locations.subtitle"),
        href: "/locations",
        actionLabel: t("pages.locations.add"),
        required: false,
        done: hasLocation,
      },
      {
        id: "hours",
        title: t("pages.availability.title"),
        description: t("pages.availability.subtitle"),
        href: "/locations",
        actionLabel: t("common.open"),
        required: false,
        done: hasHours,
      },
      {
        id: "service",
        title: t("pages.services.title"),
        description: t("pages.services.subtitle"),
        href: "/services",
        actionLabel: t("pages.services.add"),
        required: false,
        done: hasService,
      },
      {
        id: "availability",
        title: t("nav.availability"),
        description: t("pages.availability.subtitle"),
        href: "/availability",
        actionLabel: t("common.open"),
        required: false,
        done: hasAvailability,
      },
      {
        id: "catalog",
        title: t("pages.catalog.title"),
        description: t("pages.catalog.subtitle"),
        href: "/catalog",
        actionLabel: t("pages.catalog.add"),
        required: false,
        done: hasCatalog,
      },
      {
        id: "booking",
        title: t("pages.bookings.title"),
        description: t("pages.bookings.subtitle"),
        href: "/bookings",
        actionLabel: t("common.open"),
        required: false,
        done: hasBooking,
      },
      {
        id: "team",
        title: t("pages.staff.title"),
        description: t("pages.staff.subtitle"),
        href: "/settings/team",
        actionLabel: t("pages.staff.invite"),
        required: false,
        done: hasTeam,
      },
      {
        id: "coupon",
        title: t("pages.coupons.title"),
        description: t("pages.coupons.subtitle"),
        href: "/coupons",
        actionLabel: t("pages.coupons.add"),
        required: false,
        done: hasCoupon,
      },
    ];
  }, [
    t,
    profile.data,
    locations.data,
    schedules.data,
    services.data,
    catalogs.data,
    bookings.data,
    members.data,
    coupons.data,
  ]);

  const incomplete = steps.filter((step) => !step.done);
  const doneCount = steps.filter((step) => step.done).length;
  const complete = incomplete.length === 0;

  return {
    steps,
    incomplete,
    isLoading,
    doneCount,
    total: steps.length,
    progressPercent: Math.round(
      (doneCount / Math.max(steps.length, 1)) * 100,
    ),
    complete,
    trialStartedAt: profile.data?.trialStartedAt ?? null,
    trialEndsAt: profile.data?.trialEndsAt ?? null,
    onboardingRequiredCompletedAt:
      profile.data?.onboardingRequiredCompletedAt ?? null,
    refetch: async () => {
      await Promise.all([
        profile.refetch(),
        locations.refetch(),
        services.refetch(),
        schedules.refetch(),
        catalogs.refetch(),
        bookings.refetch(),
        members.refetch(),
        coupons.refetch(),
      ]);
    },
  };
}
