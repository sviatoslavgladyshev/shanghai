import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "Ateno",
  description: "Просмотр бронирования или купона Ateno",
};

export default function RootLayout({
  children,
}: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="ru">
      <body>{children}</body>
    </html>
  );
}
