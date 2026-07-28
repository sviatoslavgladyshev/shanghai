import type { Metadata, Viewport } from "next";
import "./globals.css";
import { Providers } from "./providers";

export const metadata: Metadata = {
  title: "Ateno Business",
  description:
    "Manage bookings, messages, and guest information for your business in China",
  appleWebApp: {
    capable: true,
    statusBarStyle: "default",
    title: "Ateno Business",
  },
};

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  maximumScale: 1,
  viewportFit: "cover",
  themeColor: [
    { media: "(prefers-color-scheme: light)", color: "#ffffff" },
    { media: "(prefers-color-scheme: dark)", color: "#0b1213" },
  ],
};

export default function RootLayout({
  children,
}: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en" suppressHydrationWarning>
      <head>
        <script
          dangerouslySetInnerHTML={{
            __html: `(function(){try{var k="ateno.themePreference";var p=localStorage.getItem(k)||"system";var d=window.matchMedia("(prefers-color-scheme: dark)").matches;var r=p==="dark"|| (p!=="light"&&d)?"dark":"light";var root=document.documentElement;root.dataset.themeMode=p;root.dataset.theme=r;root.style.colorScheme=r;var lk="ateno.locale";var l=localStorage.getItem(lk);if(l==="ru"||l==="en"||l==="zh-Hans"){root.lang=l==="zh-Hans"?"zh-CN":l;}else{var nav=(navigator.languages&&navigator.languages[0])||navigator.language||"en";var lower=String(nav).toLowerCase();root.lang=lower.indexOf("ru")===0?"ru":lower.indexOf("zh")===0?"zh-CN":"en";}}catch(e){}})();`,
          }}
        />
      </head>
      <body className="min-h-svh antialiased">
        <Providers>{children}</Providers>
      </body>
    </html>
  );
}
