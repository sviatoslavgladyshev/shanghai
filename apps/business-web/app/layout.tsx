import type { Metadata } from "next";
import "./globals.css";
import { Providers } from "./providers";

export const metadata: Metadata = {
  title: "Ateno для бизнеса",
  description: "Управление информацией для иностранных гостей в Китае",
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="ru" suppressHydrationWarning>
      <head>
        <script
          dangerouslySetInnerHTML={{
            __html: `(function(){try{var k="ateno.themePreference";var p=localStorage.getItem(k)||"system";var d=window.matchMedia("(prefers-color-scheme: dark)").matches;var r=p==="dark"|| (p!=="light"&&d)?"dark":"light";var root=document.documentElement;root.dataset.themeMode=p;root.dataset.theme=r;root.style.colorScheme=r;}catch(e){}})();`,
          }}
        />
      </head>
      <body>
        <Providers>{children}</Providers>
      </body>
    </html>
  );
}
