"use client";

import { useQuery, useQueryClient } from "@tanstack/react-query";
import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
} from "react";
import { apiFetch } from "./api";
import { useAuth } from "./auth-context";

export type BusinessRole = "owner" | "admin" | "manager" | "staff" | "viewer";
export type Membership = {
  businessId: string;
  businessName: string;
  role: BusinessRole;
  status: "active";
};
type Identity = {
  user: { sub: string; email: string; displayName: string };
  memberships: Membership[];
};

const rolePermissions: Record<BusinessRole, string[]> = {
  owner: ["*"],
  admin: ["members.manage", "operations.write"],
  manager: ["operations.write"],
  staff: ["operations.assigned"],
  viewer: ["read"],
};

type Value = {
  businesses: Membership[];
  activeBusiness?: Membership;
  activeBusinessId?: string;
  activeMembership?: Membership;
  role?: BusinessRole;
  permissions: string[];
  isLoading: boolean;
  selectBusiness: (id: string, seed?: Membership) => Promise<void>;
  refreshBusinesses: () => Promise<void>;
};

const Context = createContext<Value | undefined>(undefined);
export const BUSINESS_STORAGE_KEY = "ateno.lastBusinessId";

export function readPersistedBusinessId() {
  if (typeof window === "undefined") return undefined;
  try {
    return localStorage.getItem(BUSINESS_STORAGE_KEY) ?? undefined;
  } catch {
    return undefined;
  }
}

export function writePersistedBusinessId(id: string | undefined) {
  if (typeof window === "undefined") return;
  try {
    if (id) localStorage.setItem(BUSINESS_STORAGE_KEY, id);
    else localStorage.removeItem(BUSINESS_STORAGE_KEY);
  } catch {
    /* ignore */
  }
}

export function chooseBusiness(
  memberships: Membership[],
  persisted?: string | null,
) {
  if (persisted && memberships.some((x) => x.businessId === persisted)) {
    return persisted;
  }
  return memberships.length === 1 ? memberships[0].businessId : undefined;
}

export function BusinessProvider({ children }: { children: React.ReactNode }) {
  const auth = useAuth();
  const queryClient = useQueryClient();
  const [activeId, setActiveId] = useState<string | undefined>(undefined);
  const [storageReady, setStorageReady] = useState(false);

  // Restore after mount so SSR/hydration does not wipe the persisted selection.
  useEffect(() => {
    setActiveId(readPersistedBusinessId());
    setStorageReady(true);
  }, []);

  const identity = useQuery({
    queryKey: ["identity"],
    queryFn: () => apiFetch<Identity>("/me"),
    enabled: auth.isAuthenticated && !auth.isLoading,
    retry: false,
  });

  const businesses = identity.data?.memberships ?? [];

  useEffect(() => {
    if (!storageReady || !identity.data) return;
    setActiveId((current) => {
      const selected = chooseBusiness(
        businesses,
        current ?? readPersistedBusinessId() ?? null,
      );
      writePersistedBusinessId(selected);
      return selected;
    });
  }, [identity.data, businesses, storageReady]);

  const selectBusiness = useCallback(
    async (id: string, seed?: Membership) => {
      if (seed && seed.businessId === id) {
        queryClient.setQueryData<Identity>(["identity"], (current) => {
          if (!current) {
            return {
              user: { sub: "", email: "", displayName: "" },
              memberships: [seed],
            };
          }
          const rest = (current.memberships ?? []).filter(
            (row) => row.businessId !== id,
          );
          return { ...current, memberships: [...rest, seed] };
        });
      } else {
        // Force a network read — after create, a warm cache can still omit the
        // new membership until the default staleTime expires.
        const next = await queryClient.fetchQuery({
          queryKey: ["identity"],
          queryFn: () => apiFetch<Identity>("/me"),
          staleTime: 0,
        });
        if (!(next.memberships ?? []).some((x) => x.businessId === id)) {
          throw new Error("Business membership is no longer active.");
        }
      }
      await queryClient.cancelQueries({
        predicate: (q) => q.queryKey[0] === "business",
      });
      setActiveId(id);
      writePersistedBusinessId(id);
      await queryClient.invalidateQueries({
        predicate: (q) => q.queryKey[0] === "business",
      });
    },
    [queryClient],
  );

  const refreshBusinesses = useCallback(async () => {
    await queryClient.fetchQuery({
      queryKey: ["identity"],
      queryFn: () => apiFetch<Identity>("/me"),
      staleTime: 0,
    });
  }, [queryClient]);

  const activeBusiness = businesses.find((x) => x.businessId === activeId);

  const isLoading =
    auth.isLoading ||
    (auth.isAuthenticated && !storageReady) ||
    (auth.isAuthenticated && !identity.isSuccess && !identity.isError);

  const value = useMemo<Value>(
    () => ({
      businesses,
      activeBusiness,
      activeBusinessId: activeBusiness?.businessId,
      activeMembership: activeBusiness,
      role: activeBusiness?.role,
      permissions: activeBusiness ? rolePermissions[activeBusiness.role] : [],
      isLoading,
      selectBusiness,
      refreshBusinesses,
    }),
    [businesses, activeBusiness, isLoading, selectBusiness, refreshBusinesses],
  );

  return <Context.Provider value={value}>{children}</Context.Provider>;
}

export function useBusiness() {
  const value = useContext(Context);
  if (!value) throw new Error("BusinessProvider is missing");
  return value;
}
