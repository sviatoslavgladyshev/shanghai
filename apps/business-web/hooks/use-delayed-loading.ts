"use client";

import { useEffect, useRef, useState } from "react";

/**
 * Avoids flicker for sub-~delayMs loads, and once shown keeps the loader
 * visible for at least minVisibleMs after loading ends.
 */
export function useDelayedLoading(
  isLoading: boolean,
  delayMs = 200,
  minVisibleMs = 300,
): boolean {
  const [visible, setVisible] = useState(false);
  const shownAtRef = useRef<number | null>(null);
  const hideTimerRef = useRef<number | null>(null);
  const showTimerRef = useRef<number | null>(null);

  useEffect(() => {
    if (isLoading) {
      if (hideTimerRef.current) {
        window.clearTimeout(hideTimerRef.current);
        hideTimerRef.current = null;
      }
      if (visible) return;
      showTimerRef.current = window.setTimeout(() => {
        shownAtRef.current = Date.now();
        setVisible(true);
      }, delayMs);
      return () => {
        if (showTimerRef.current) window.clearTimeout(showTimerRef.current);
      };
    }

    if (showTimerRef.current) {
      window.clearTimeout(showTimerRef.current);
      showTimerRef.current = null;
    }

    if (!visible) return;

    const shownAt = shownAtRef.current ?? Date.now();
    const remaining = Math.max(0, minVisibleMs - (Date.now() - shownAt));
    hideTimerRef.current = window.setTimeout(() => {
      shownAtRef.current = null;
      setVisible(false);
    }, remaining);

    return () => {
      if (hideTimerRef.current) window.clearTimeout(hideTimerRef.current);
    };
  }, [isLoading, delayMs, minVisibleMs, visible]);

  return visible;
}
