import type { Metadata } from "next";
import { fetchPublicJson } from "@/lib/api";

type CouponPublic = {
  title: string;
  description: string;
  businessName: string;
  type: string;
  status: string;
  code: string | null;
  discountLabel: string | null;
  startsAt: string;
  expiresAt: string;
  expiresLabel?: string | null;
  termsExcerpt: string | null;
};

type PageProps = { params: Promise<{ token: string }> };

function formatDate(value: string): string {
  try {
    return new Intl.DateTimeFormat("ru-RU", {
      dateStyle: "long",
    }).format(new Date(value));
  } catch {
    return value;
  }
}

export async function generateMetadata({
  params,
}: PageProps): Promise<Metadata> {
  const { token } = await params;
  const data = await fetchPublicJson<CouponPublic>(
    `/public/coupons/${encodeURIComponent(token)}`,
  );
  if (!data) {
    return { title: "Купон не найден · Ateno" };
  }
  const description = [
    data.businessName,
    data.discountLabel,
    data.code ? `код ${data.code}` : null,
  ]
    .filter(Boolean)
    .join(" · ");
  return {
    title: `${data.businessName} · Ateno`,
    description,
    openGraph: {
      title: `${data.discountLabel ? `${data.discountLabel} · ` : ""}${data.title}`,
      description,
      type: "website",
    },
  };
}

export default async function CouponSharePage({ params }: PageProps) {
  const { token } = await params;
  const data = await fetchPublicJson<CouponPublic>(
    `/public/coupons/${encodeURIComponent(token)}`,
  );

  if (!data) {
    return (
      <main className="shell">
        <p className="brand">Ateno</p>
        <section className="card empty">
          <h1>Ссылка недоступна</h1>
          <p className="lead">
            Купон не найден или ссылка устарела. Попросите отправителя
            поделиться снова из приложения Ateno.
          </p>
        </section>
      </main>
    );
  }

  const expiry =
    data.expiresLabel?.trim() ||
    (data.expiresAt ? formatDate(data.expiresAt) : "—");

  return (
    <main className="shell">
      <p className="brand">Ateno</p>
      <section className="card">
        <p className="eyebrow">Купон</p>
        <h1>{data.businessName}</h1>
        <p className="lead">
          {data.discountLabel ? `${data.discountLabel} · ` : ""}
          {data.title}
        </p>
        <dl className="meta">
          <div>
            <dt>Статус</dt>
            <dd>{data.status}</dd>
          </div>
          {data.code ? (
            <div>
              <dt>Код</dt>
              <dd>{data.code}</dd>
            </div>
          ) : null}
          {data.description ? (
            <div>
              <dt>Описание</dt>
              <dd>{data.description}</dd>
            </div>
          ) : null}
          <div>
            <dt>Действует до</dt>
            <dd>{expiry}</dd>
          </div>
          {data.termsExcerpt ? (
            <div>
              <dt>Условия</dt>
              <dd>{data.termsExcerpt}</dd>
            </div>
          ) : null}
        </dl>
        <p className="footer-note">
          Это страница для просмотра деталей. Активация и использование купона —
          в приложении Ateno.
        </p>
      </section>
    </main>
  );
}
