import type { BusinessCategoryId } from "@/lib/china-business-options";

export function guessBusinessCategoryFromAmap(
  amapCategoryName: string | null | undefined,
  amapPoiName: string | null | undefined,
): BusinessCategoryId | null {
  const text = [amapCategoryName, amapPoiName].filter(Boolean).join(" ").trim();
  if (!text) return null;

  // AMap returns category/type in a mostly Chinese taxonomy.
  // This is a best-effort guess to prefill the required app category.
  if (
    /咖啡|coffee|cafe|茶饮|tea/i.test(text) ||
    /咖啡馆/.test(text) ||
    /Coffee/i.test(text)
  )
    return "cafe";

  if (
    /餐饮|餐厅|饭店|美食|火锅|料理|西餐|披萨|汉堡|烧烤|餐馆|小吃/.test(text) ||
    /restaurant|dining|food|eatery|cuisine/i.test(text)
  )
    return "restaurant";

  if (/医院|诊所|门诊|诊疗|医疗/.test(text)) return "clinic";
  if (/水疗|足疗|spa|桑拿|按摩|理疗|养生/.test(text)) return "spa";
  if (/酒店|宾馆|度假|公寓|客栈/.test(text)) return "hotel";

  if (
    /商场|超市|购物|百货|便利店|商店|零售/.test(text) ||
    /shop|store|supermarket|mall|retail/i.test(text)
  )
    return "shopping";

  if (/酒吧|bar|夜店|夜总会|KTV/.test(text)) return "bar";
  if (/美容|美发|美甲|美体|美妆/.test(text)) return "beauty";
  if (/健身|瑜伽|运动|体育馆|游泳/.test(text)) return "fitness";

  // We got *some* category/type from AMap but can't confidently map it
  // to one of our buckets — still prefill with "other".
  return "other";
}

