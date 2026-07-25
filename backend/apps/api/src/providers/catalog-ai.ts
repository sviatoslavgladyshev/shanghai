import { z } from "zod";
import { config } from "../config.js";
import { ApiError } from "../lib/errors.js";

const localized = z.record(z.string(), z.string()).default({});

export const extractedCatalogSchema = z.object({
  title: localized.optional(),
  description: localized.optional(),
  sections: z
    .array(
      z.object({
        title: localized,
        items: z
          .array(
            z.object({
              title: localized,
              description: localized.optional(),
              price_minor: z.number().int().nonnegative().nullable().optional(),
              currency: z.string().min(3).max(8).default("CNY"),
              tags: z.array(z.string()).default([]),
            }),
          )
          .default([]),
      }),
    )
    .default([]),
});

export type ExtractedCatalog = z.infer<typeof extractedCatalogSchema>;

const kindHints: Record<string, string> = {
  MENU: "This is a restaurant / cafe food & drink menu.",
  PRODUCTS: "This is a retail product list / price board.",
  TREATMENTS: "This is a spa, clinic, or beauty treatment price list.",
  SERVICES_LIST: "This is a list of bookable or offered services with prices.",
  CUSTOM: "This is a business offering list.",
};

function buildPrompt(kind: string) {
  return `You extract structured catalog data from business photos for travelers in China.
${kindHints[kind] ?? kindHints.CUSTOM}

Return ONLY valid JSON with this shape:
{
  "title": {"ru":"...", "en":"...", "zh-Hans":"..."},
  "description": {"ru":"...", "en":"...", "zh-Hans":"..."},
  "sections": [
    {
      "title": {"ru":"...", "en":"...", "zh-Hans":"..."},
      "items": [
        {
          "title": {"ru":"...", "en":"...", "zh-Hans":"..."},
          "description": {"ru":"...", "en":"...", "zh-Hans":"..."},
          "price_minor": 3800,
          "currency": "CNY",
          "tags": ["spicy"]
        }
      ]
    }
  ]
}

Rules:
- price_minor is integer fen/cents (¥38.00 → 3800). Use null if price is missing or "market price".
- Prefer CNY. Keep original dish/product names in zh-Hans when visible; add ru and en translations when possible.
- Group into sensible sections (e.g. Drinks, Mains, Desserts).
- Ignore decorative text, WeChat QR codes, and addresses.
- If the image is unreadable, return {"title":{"en":"Menu"},"sections":[]}.`;
}

export function isCatalogAiConfigured() {
  return Boolean(config.OPENAI_API_KEY);
}

export async function extractCatalogFromImages(input: {
  kind: string;
  images: Array<{ mimeType: string; bytes: Buffer }>;
}) {
  if (!config.OPENAI_API_KEY) {
    throw new ApiError(
      503,
      "CATALOG_AI_UNAVAILABLE",
      "Menu AI is not configured. Set OPENAI_API_KEY to enable photo extraction.",
    );
  }
  if (input.images.length === 0) {
    throw new ApiError(400, "CATALOG_AI_NO_IMAGES", "Upload at least one photo to analyze.");
  }

  const content: Array<Record<string, unknown>> = [
    { type: "text", text: buildPrompt(input.kind) },
  ];
  for (const image of input.images.slice(0, 4)) {
    content.push({
      type: "image_url",
      image_url: {
        url: `data:${image.mimeType};base64,${image.bytes.toString("base64")}`,
      },
    });
  }

  const response = await fetch(`${config.OPENAI_BASE_URL.replace(/\/$/, "")}/chat/completions`, {
    method: "POST",
    headers: {
      authorization: `Bearer ${config.OPENAI_API_KEY}`,
      "content-type": "application/json",
    },
    body: JSON.stringify({
      model: config.OPENAI_VISION_MODEL,
      temperature: 0.1,
      response_format: { type: "json_object" },
      messages: [{ role: "user", content }],
    }),
  });

  const payload = (await response.json().catch(() => ({}))) as {
    error?: { message?: string };
    choices?: Array<{ message?: { content?: string } }>;
    model?: string;
  };
  if (!response.ok) {
    throw new ApiError(
      502,
      "CATALOG_AI_FAILED",
      payload.error?.message ?? `Vision model request failed (${response.status}).`,
    );
  }

  const rawText = payload.choices?.[0]?.message?.content ?? "{}";
  let parsed: unknown;
  try {
    parsed = JSON.parse(rawText);
  } catch {
    throw new ApiError(502, "CATALOG_AI_BAD_JSON", "Vision model returned invalid JSON.");
  }

  const extracted = extractedCatalogSchema.parse(parsed);
  return {
    extracted,
    model: payload.model ?? config.OPENAI_VISION_MODEL,
    raw: parsed,
  };
}
