import type { Metadata } from "next";
import { apiBaseUrl, fetchPublicJson } from "@/lib/api";

type BookingPublic = {
  businessName: string;
  status: string;
  confirmationCode: string;
  timezone: string;
  startsAt: string;
  endsAt: string | null;
  partySize: number;
  locationName: string | null;
  locationAddress: string | null;
  whenLabel: string;
  icsPath: string;
};

type PageProps = { params: Promise<{ token: string }> };

export async function generateMetadata({
  params,
}: PageProps): Promise<Metadata> {
  const { token } = await params;
  const data = await fetchPublicJson<BookingPublic>(
    `/public/bookings/${encodeURIComponent(token)}`,
  );
  if (!data) {
    return { title: "Бронирование не найдено · Ateno" };
  }
  return {
    title: `${data.businessName} · Ateno`,
    description: `${data.whenLabel} · код ${data.confirmationCode}`,
    openGraph: {
      title: `Бронирование · ${data.businessName}`,
      description: `${data.whenLabel} · ${data.partySize} гост. · ${data.confirmationCode}`,
      type: "website",
    },
  };
}

export default async function BookingSharePage({ params }: PageProps) {
  const { token } = await params;
  const data = await fetchPublicJson<BookingPublic>(
    `/public/bookings/${encodeURIComponent(token)}`,
  );

  if (!data) {
    return (
      <main className="shell">
        <p className="brand">Ateno</p>
        <section className="card empty">
          <h1>Ссылка недоступна</h1>
          <p className="lead">
            Бронирование не найдено или ссылка устарела. Попросите отправителя
            поделиться снова из приложения Ateno.
          </p>
        </section>
      </main>
    );
  }

  const icsHref = `${apiBaseUrl()}${data.icsPath}`;
  const place = data.locationAddress || data.locationName || "—";

  return (
    <main className="shell">
      <p className="brand">Ateno</p>
      <section className="card">
        <p className="eyebrow">Бронирование</p>
        <h1>{data.businessName}</h1>
        <p className="lead">{data.whenLabel}</p>
        <dl className="meta">
          <div>
            <dt>Статус</dt>
            <dd>{data.status}</dd>
          </div>
          <div>
            <dt>Гостей</dt>
            <dd>{data.partySize}</dd>
          </div>
          <div>
            <dt>Код</dt>
            <dd>{data.confirmationCode}</dd>
          </div>
          <div>
            <dt>Адрес</dt>
            <dd>{place}</dd>
          </div>
        </dl>
        <div className="actions">
          <a className="button primary" href={icsHref}>
            Добавить в календарь
          </a>
        </div>
        <p className="footer-note">
          Это страница для просмотра деталей. Управление бронированием —
          в приложении Ateno.
        </p>
      </section>
    </main>
  );
}
