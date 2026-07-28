"use client";

import { useEffect } from "react";
import { useRouter } from "next/navigation";
import { loadRuntimeConfig } from "@/lib/runtime-config";

/** UI preview (mock) lands on auth so the sign-in/up screens can be worked on. */
export default function Home() {
  const router = useRouter();

  useEffect(() => {
    void loadRuntimeConfig().then((config) => {
      router.replace(config.authMode === "mock" ? "/sign-in" : "/overview");
    });
  }, [router]);

  return null;
}
