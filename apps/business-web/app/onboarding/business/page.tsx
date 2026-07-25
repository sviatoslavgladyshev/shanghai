"use client";

import { FormEvent, useState } from "react";
import { useRouter } from "next/navigation";
import { apiFetch } from "@/lib/api";
import { useBusiness } from "@/lib/business-context";
import { CatalogPanel } from "@/components/catalog-panel";

export default function BusinessOnboarding() {
  const router = useRouter();
  const business = useBusiness();
  const [step, setStep] = useState<"profile" | "catalog">("profile");
  const [createdBusinessId, setCreatedBusinessId] = useState<string>();
  const [error, setError] = useState("");
  const [saving, setSaving] = useState(false);

  async function finish() {
    await business.refreshBusinesses();
    router.replace("/overview");
  }

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setSaving(true);
    setError("");
    const data = Object.fromEntries(new FormData(event.currentTarget));
    try {
      const result = await apiFetch<{ business: { id: string } }>("/businesses", {
        method: "POST",
        body: JSON.stringify(data),
      });
      localStorage.setItem("ateno.lastBusinessId", result.business.id);
      setCreatedBusinessId(result.business.id);
      await business.refreshBusinesses();
      await business.selectBusiness(result.business.id);
      setStep("catalog");
      setSaving(false);
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
      setSaving(false);
    }
  }

  if (step === "catalog" && createdBusinessId) {
    return (
      <main className="auth-page">
        <section className="auth-card" style={{ maxWidth: 860 }}>
          <span className="eyebrow">ШАГ 2 · НЕОБЯЗАТЕЛЬНО</span>
          <h1>Добавьте меню или прайс</h1>
          <p>
            Рестораны — меню, клиники и спа — процедуры, магазины — товары.
            Можно заполнить вручную, загрузить фото, или пропустить и сделать позже.
          </p>
          <CatalogPanel
            enabled
            businessId={createdBusinessId}
            variant="onboarding"
            onSkip={() => void finish()}
            onDone={() => void finish()}
          />
        </section>
      </main>
    );
  }

  return (
    <main className="auth-page">
      <section className="auth-card" style={{ maxWidth: 760 }}>
        <span className="eyebrow">НОВЫЙ БИЗНЕС · ШАГ 1</span>
        <h1>Создайте рабочее пространство</h1>
        <p>Вы автоматически станете владельцем сразу после создания.</p>
        <form className="auth-form" onSubmit={submit}>
          <label>
            Название
            <input name="name" required minLength={2} />
          </label>
          <div className="form-grid">
            <label>
              Категория
              <input name="category" required placeholder="Ресторан, клиника…" />
            </label>
            <label>
              Страна или регион
              <input name="countryRegion" required defaultValue="China" />
            </label>
            <label>
              Город
              <input name="city" required />
            </label>
            <label>
              Адрес
              <input name="address" />
            </label>
            <label>
              Контактный email
              <input name="contactEmail" type="email" required />
            </label>
            <label>
              Телефон
              <input name="phone" />
            </label>
            <label>
              Часовой пояс
              <input name="timezone" required defaultValue="Asia/Shanghai" />
            </label>
          </div>
          <label>
            Описание
            <textarea name="description" rows={4} />
          </label>
          {error && <p className="auth-error">{error}</p>}
          <button className="primary-button" disabled={saving}>
            {saving ? "Создаём…" : "Далее"}
          </button>
        </form>
      </section>
    </main>
  );
}
