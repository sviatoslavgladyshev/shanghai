import type { Metadata } from "next";
import "./styles.css";
import { AdminAuthProvider } from "@/lib/admin-auth-context";
import { ThemeProvider } from "@/lib/theme";

export const metadata: Metadata = {
  title: "Ateno Platform Admin",
  robots: { index: false, follow: false },
  icons: { icon: [{ url: "/favicon.ico" }] },
};

export default function Layout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" suppressHydrationWarning>
      <head>
        <script
          dangerouslySetInnerHTML={{
            __html: `(function(){try{var k="ateno.admin.themePreference";var p=localStorage.getItem(k)||"system";var d=window.matchMedia("(prefers-color-scheme: dark)").matches;var r=p==="dark"|| (p!=="light"&&d)?"dark":"light";var root=document.documentElement;root.dataset.themeMode=p;root.dataset.theme=r;root.style.colorScheme=r;}catch(e){}})();`,
          }}
        />
      </head>
      <body>
        <ThemeProvider>
          <AdminAuthProvider>{children}</AdminAuthProvider>
        </ThemeProvider>
      </body>
    </html>
  );
}
