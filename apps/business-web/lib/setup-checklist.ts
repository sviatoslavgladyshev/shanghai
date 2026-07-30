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
        title: t("setup.steps.profileDetails.title"),
        description: t("setup.steps.profileDetails.description"),
        href: "/settings",
        actionLabel: t("setup.steps.profileDetails.action"),
        required: false,
        done: hasProfileDetails,
      },
      {
        id: "location",
        title: t("setup.steps.location.title"),
        description: t("setup.steps.location.description"),
        href: "/locations",
        actionLabel: t("setup.steps.location.action"),
        required: false,
        done: hasLocation,
      },
      {
        id: "hours",
        title: t("setup.steps.hours.title"),
        description: t("setup.steps.hours.description"),
        href: "/locations",
        actionLabel: t("setup.steps.hours.action"),
        required: false,
        done: hasHours,
      },
      {
        id: "service",
        title: t("setup.steps.service.title"),
        description: t("setup.steps.service.description"),
        href: "/services",
        actionLabel: t("setup.steps.service.action"),
        required: false,
        done: hasService,
      },
      {
        id: "availability",
        title: t("setup.steps.availability.title"),
        description: t("setup.steps.availability.description"),
        href: "/availability",
        actionLabel: t("setup.steps.availability.action"),
        required: false,
        done: hasAvailability,
      },
      {
        id: "catalog",
        title: t("setup.steps.catalog.title"),
        description: t("setup.steps.catalog.description"),
        href: "/catalog",
        actionLabel: t("setup.steps.catalog.action"),
        required: false,
        done: hasCatalog,
      },
      {
        id: "booking",
        title: t("setup.steps.booking.title"),
        description: t("setup.steps.booking.description"),
        href: "/bookings",
        actionLabel: t("setup.steps.booking.action"),
        required: false,
        done: hasBooking,
      },
      {
        id: "team",
        title: t("setup.steps.team.title"),
        description: t("setup.steps.team.description"),
        href: "/settings/team",
        actionLabel: t("setup.steps.team.action"),
        required: false,
        done: hasTeam,
      },
      {
        id: "coupon",
        title: t("setup.steps.coupon.title"),
        description: t("setup.steps.coupon.description"),
        href: "/coupons",
        actionLabel: t("setup.steps.coupon.action"),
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
