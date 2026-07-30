"use client";

declare global {
  interface Window {
    _AMapSecurityConfig?: { securityJsCode?: string };
    AMap?: {
      Map: new (container: HTMLElement, options: Record<string, unknown>) => {
        setCenter: (center: [number, number]) => void;
        setZoom: (zoom: number) => void;
        add: (overlay: unknown) => void;
        remove: (overlay: unknown) => void;
        destroy: () => void;
      };
      Marker: new (options: Record<string, unknown>) => {
        on?: (event: string, listener: (event: { lnglat: { getLng(): number; getLat(): number } }) => void) => void;
      };
    };
  }
}

let loader: Promise<void> | undefined;
export function loadAmapJs(webKey: string, securityCode?: string | null) {
  if (typeof window === "undefined") return Promise.reject(new Error("Map is unavailable."));
  if (window.AMap) return Promise.resolve();
  if (loader) return loader;
  loader = new Promise((resolve, reject) => {
    if (securityCode) window._AMapSecurityConfig = { securityJsCode: securityCode };
    const script = document.createElement("script");
    script.src = `https://webapi.amap.com/maps?v=2.0&key=${encodeURIComponent(webKey)}`;
    script.async = true;
    script.onload = () => resolve();
    script.onerror = () => {
      loader = undefined;
      reject(new Error("Map failed to load."));
    };
    document.head.appendChild(script);
  });
  return loader;
}
