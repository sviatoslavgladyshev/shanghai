export type OnboardingStep = {
  id: string;
  title: string;
  description: string;
  status: "complete" | "current" | "upcoming";
};

// DEMO ONLY: replace this adapter with Firebase before production.
export const demoBusiness = {
  id: "demo-lumin-dental",
  environment: "demo" as const,
  names: {
    zhHans: "路明国际口腔",
    en: "Lumin International Dental",
    ru: "Международная стоматология Лумин",
  },
  category: "口腔诊所 · Dental clinic",
  addressZhHans: "上海市静安区南京西路88号",
  descriptionRu: "Демонстрационная клиника с англоязычной записью и оплатой зарубежными картами.",
  acceptsForeigners: true,
  languages: ["中文", "English"],
  payments: ["Alipay", "WeChat Pay", "Foreign cards"],
};

export const onboardingSteps: OnboardingStep[] = [
  { id: "account", title: "创建账户", description: "Account created", status: "complete" },
  { id: "claim", title: "认领或创建商户", description: "Claim or create listing", status: "complete" },
  { id: "profile", title: "完善商户资料", description: "Complete the profile below", status: "current" },
  { id: "translation", title: "检查俄语翻译", description: "Review machine-generated Russian", status: "upcoming" },
  { id: "submit", title: "提交审核", description: "Submit for publication", status: "upcoming" },
];
