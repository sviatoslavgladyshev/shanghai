"use client";

import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { useAuth } from "@/lib/auth-context";
import {
  Bell, BookOpen, CalendarDays, CalendarRange, ChartNoAxesCombined, Clock3, LayoutDashboard,
  LogOut, MapPin, MessageCircle, QrCode, Settings, Sparkles, Tags, Users, Utensils,
} from "lucide-react";
import { useEffect } from "react";
import { useBusiness } from "@/lib/business-context";
import { ThemeToggle } from "@/lib/theme";

const navigation = [
  ["overview", "Обзор", LayoutDashboard], ["calendar", "Календарь", CalendarDays],
  ["bookings", "Бронирования", CalendarRange], ["scan", "Сканер", QrCode],
  ["messages", "Сообщения", MessageCircle],
  ["catalog", "Каталог", BookOpen],
  ["services", "Услуги", Utensils], ["staff", "Сотрудники", Users],
  ["availability", "Доступность", Clock3], ["coupons", "Купоны", Tags],
  ["customers", "Клиенты", Users], ["notifications", "Уведомления", Bell],
  ["analytics", "Аналитика", ChartNoAxesCombined], ["locations", "Локации", MapPin],
  ["settings", "Настройки", Settings],
  ["settings/team", "Команда и доступ", Users],
] as const;

export function DashboardShell({ children }: { children: React.ReactNode }) {
  const auth = useAuth();
  const pathname = usePathname();
  const router = useRouter();
  const business = useBusiness();
  useEffect(() => {
    if (!auth.isLoading && !auth.isAuthenticated) {
      router.replace(`/sign-in?returnTo=${encodeURIComponent(pathname)}`);
    }
  }, [auth.isLoading, auth.isAuthenticated, router]);
  useEffect(() => {
    if (auth.isAuthenticated && !business.isLoading) {
      if (business.businesses.length === 0) router.replace("/onboarding/business");
      else if (!business.activeBusinessId) router.replace("/select-business");
    }
  }, [auth.isAuthenticated, business.isLoading, business.businesses.length, business.activeBusinessId, router, pathname]);
  if (auth.isLoading || business.isLoading) return <main className="loading">Загружаем рабочее пространство…</main>;
  if (!auth.isAuthenticated) return null;
  if (!business.activeBusiness) return <main className="loading">Загружаем доступные бизнесы…</main>;
  return (
    <div className="dashboard">
      <aside className="sidebar">
        <div className="brand"><span><Sparkles size={19}/></span><div><b>Ateno Business</b><small>China operations</small></div></div>
        <div className="business-switcher"><select value={business.activeBusinessId}
          onChange={event=>void business.selectBusiness(event.target.value)}>
          {business.businesses.map(item=><option value={item.businessId} key={item.businessId}>{item.businessName} · {item.role}</option>)}
        </select></div>
        <nav>{navigation.map(([path, label, Icon]) => (
          <Link key={path} href={`/${path}`} className={pathname === `/${path}` ? "active" : ""}>
            <Icon size={18}/>{label}
          </Link>
        ))}</nav>
        <button className="signout" onClick={() => void auth.signOut()}><LogOut size={17}/>Выйти</button>
      </aside>
      <div className="workspace">
        <header>
          <div><small>Рабочее пространство</small><b>Управление бизнесом</b></div>
          <div className="header-actions">
            <ThemeToggle compact />
            <Link href="/notifications" className="header-bell"><Bell size={19}/></Link>
          </div>
        </header>
        <main>{children}</main>
      </div>
    </div>
  );
}
