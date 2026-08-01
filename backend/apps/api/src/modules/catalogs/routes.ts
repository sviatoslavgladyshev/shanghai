import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { pool } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";
import { requireBusinessAccess, requireBusinessPermission } from "../commerce/support.js";
import { extractCatalogFromImages, isCatalogAiConfigured } from "../../providers/catalog-ai.js";
import { createDownload, getObjectBytes } from "../../providers/storage.js";

const uuid = z.string().uuid();
const localized = z.record(z.string(), z.string()).default({});
const catalogKind = z.enum(["MENU", "PRODUCTS", "TREATMENTS", "SERVICES_LIST", "CUSTOM"]);
const catalogStatus = z.enum(["DRAFT", "PUBLISHED", "ARCHIVED"]);

function pickLocalized(value: Record<string, string> | null | undefined) {
  if (!value || typeof value !== "object") return "";
  return value.ru || value.en || value["zh-Hans"] || value.zh || Object.values(value)[0] || "";
}

async function loadCatalogTree(catalogId: string, opts?: { includeUnavailable?: boolean }) {
  const catalog = (
    await pool.query(`SELECT * FROM business_catalogs WHERE id=$1`, [catalogId])
  ).rows[0];
  if (!catalog) return null;

  const sections = (
    await pool.query(
      `SELECT * FROM catalog_sections WHERE catalog_id=$1 ORDER BY sort_order, created_at`,
      [catalogId],
    )
  ).rows;

  const items = (
    await pool.query(
      `SELECT i.*
         FROM catalog_items i
         JOIN catalog_sections s ON s.id=i.section_id
        WHERE s.catalog_id=$1
          AND ($2::boolean OR i.is_available)
        ORDER BY i.sort_order, i.created_at`,
      [catalogId, opts?.includeUnavailable ?? true],
    )
  ).rows;

  const media = (
    await pool.query(
      `SELECT id, storage_key, mime_type, size_bytes, created_at
         FROM media
        WHERE entity_type='CATALOG_SOURCE' AND entity_id=$1
        ORDER BY sort_order, created_at`,
      [catalogId],
    )
  ).rows;

  const photos = await Promise.all(
    media.map(async (row) => ({
      id: row.id,
      mimeType: row.mime_type,
      sizeBytes: Number(row.size_bytes),
      url: await createDownload(row.storage_key),
      createdAt: row.created_at,
    })),
  );

  const itemsBySection = new Map<string, typeof items>();
  for (const item of items) {
    const list = itemsBySection.get(item.section_id) ?? [];
    list.push(item);
    itemsBySection.set(item.section_id, list);
  }

  return {
    ...catalog,
    photos,
    sections: sections.map((section) => ({
      ...section,
      items: itemsBySection.get(section.id) ?? [],
    })),
  };
}

async function replaceCatalogContents(
  catalogId: string,
  extracted: {
    title?: Record<string, string>;
    description?: Record<string, string>;
    sections: Array<{
      title: Record<string, string>;
      items: Array<{
        title: Record<string, string>;
        description?: Record<string, string>;
        price_minor?: number | null;
        currency?: string;
        tags?: string[];
      }>;
    }>;
  },
) {
  const client = await pool.connect();
  try {
    await client.query("BEGIN");
    if (extracted.title || extracted.description) {
      await client.query(
        `UPDATE business_catalogs
            SET title=COALESCE($2,title),
                description=COALESCE($3,description),
                updated_at=now()
          WHERE id=$1`,
        [
          catalogId,
          extracted.title ? JSON.stringify(extracted.title) : null,
          extracted.description ? JSON.stringify(extracted.description) : null,
        ],
      );
    }
    await client.query(
      `DELETE FROM catalog_items
        WHERE section_id IN (SELECT id FROM catalog_sections WHERE catalog_id=$1)`,
      [catalogId],
    );
    await client.query(`DELETE FROM catalog_sections WHERE catalog_id=$1`, [catalogId]);

    let sectionOrder = 0;
    for (const section of extracted.sections) {
      const sectionRow = (
        await client.query(
          `INSERT INTO catalog_sections(catalog_id,title,sort_order)
           VALUES($1,$2::jsonb,$3) RETURNING id`,
          [catalogId, JSON.stringify(section.title ?? {}), sectionOrder++],
        )
      ).rows[0];
      let itemOrder = 0;
      for (const item of section.items ?? []) {
        await client.query(
          `INSERT INTO catalog_items(
             section_id,title,description,price_minor,currency,tags,sort_order
           ) VALUES($1,$2::jsonb,$3::jsonb,$4,$5,$6,$7)`,
          [
            sectionRow.id,
            JSON.stringify(item.title ?? {}),
            JSON.stringify(item.description ?? {}),
            item.price_minor ?? null,
            item.currency ?? "CNY",
            item.tags ?? [],
            itemOrder++,
          ],
        );
      }
    }
    await client.query("COMMIT");
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    client.release();
  }
}

export async function catalogRoutes(app: FastifyInstance) {
  app.get("/business/catalog-capabilities", async () => ({
    data: {
      aiEnabled: isCatalogAiConfigured(),
      modes: isCatalogAiConfigured()
        ? ["ai_photo", "manual", "photos_only"]
        : ["manual", "photos_only"],
      kinds: ["MENU", "PRODUCTS", "TREATMENTS", "SERVICES_LIST", "CUSTOM"],
    },
  }));

  // Public read for Flutter / guests — published catalogs only.
  app.get("/businesses/:businessId/catalogs", async (request) => {
    const { businessId } = z.object({ businessId: uuid }).parse(request.params);
    const query = z
      .object({
        kind: catalogKind.optional(),
        includeDraft: z.coerce.boolean().optional().default(false),
      })
      .parse(request.query);

    if (query.includeDraft) {
      await requireBusinessAccess(pool, request, businessId);
    }

    const catalogs = (
      await pool.query(
        `SELECT id,business_id,kind,title,description,status,sort_order,updated_at
           FROM business_catalogs
          WHERE business_id=$1
            AND ($2::text IS NULL OR kind=$2)
            AND ($3::boolean OR status='PUBLISHED')
          ORDER BY sort_order, created_at`,
        [businessId, query.kind ?? null, query.includeDraft],
      )
    ).rows;

    const trees = [];
    for (const catalog of catalogs) {
      const tree = await loadCatalogTree(catalog.id, {
        includeUnavailable: query.includeDraft,
      });
      if (tree) trees.push(tree);
    }
    return { data: trees };
  });

  app.get("/businesses/:businessId/catalogs/:catalogId", async (request) => {
    const params = z
      .object({ businessId: uuid, catalogId: uuid })
      .parse(request.params);
    const catalog = await loadCatalogTree(params.catalogId, { includeUnavailable: true });
    if (!catalog || catalog.business_id !== params.businessId) {
      throw new ApiError(404, "CATALOG_NOT_FOUND", "Catalog was not found.");
    }
    if (catalog.status !== "PUBLISHED") {
      await requireBusinessAccess(pool, request, params.businessId);
    }
    return { data: catalog };
  });

  app.post("/business/catalogs", async (request, reply) => {
    const auth = requireUser(request);
    const body = z
      .object({
        businessId: uuid,
        kind: catalogKind.default("MENU"),
        title: localized.optional(),
        description: localized.optional(),
      })
      .parse(request.body);
    await requireBusinessPermission(pool, request, body.businessId, "business.update");

    const defaultTitle =
      body.title && Object.keys(body.title).length > 0
        ? body.title
        : {
            ru:
              body.kind === "MENU"
                ? "Меню"
                : body.kind === "PRODUCTS"
                  ? "Товары"
                  : body.kind === "TREATMENTS"
                    ? "Услуги / процедуры"
                    : "Каталог",
            en:
              body.kind === "MENU"
                ? "Menu"
                : body.kind === "PRODUCTS"
                  ? "Products"
                  : body.kind === "TREATMENTS"
                    ? "Treatments"
                    : "Catalog",
            "zh-Hans": body.kind === "MENU" ? "菜单" : "目录",
          };

    const row = (
      await pool.query(
        `INSERT INTO business_catalogs(business_id,kind,title,description,status)
         VALUES($1,$2,$3::jsonb,$4::jsonb,'DRAFT')
         RETURNING *`,
        [
          body.businessId,
          body.kind,
          JSON.stringify(defaultTitle),
          JSON.stringify(body.description ?? {}),
        ],
      )
    ).rows[0];
    void auth;
    return reply.code(201).send({ data: row });
  });

  app.patch("/business/catalogs/:catalogId", async (request) => {
    const { catalogId } = z.object({ catalogId: uuid }).parse(request.params);
    const body = z
      .object({
        businessId: uuid,
        title: localized.optional(),
        description: localized.optional(),
        status: catalogStatus.optional(),
        sortOrder: z.number().int().optional(),
      })
      .parse(request.body);
    await requireBusinessPermission(pool, request, body.businessId, "business.update");

    const row = (
      await pool.query(
        `UPDATE business_catalogs
            SET title=COALESCE($3::jsonb,title),
                description=COALESCE($4::jsonb,description),
                status=COALESCE($5,status),
                sort_order=COALESCE($6,sort_order),
                updated_at=now()
          WHERE id=$1 AND business_id=$2
        RETURNING *`,
        [
          catalogId,
          body.businessId,
          body.title ? JSON.stringify(body.title) : null,
          body.description ? JSON.stringify(body.description) : null,
          body.status ?? null,
          body.sortOrder ?? null,
        ],
      )
    ).rows[0];
    if (!row) throw new ApiError(404, "CATALOG_NOT_FOUND", "Catalog was not found.");
    return { data: await loadCatalogTree(catalogId, { includeUnavailable: true }) };
  });

  app.delete("/business/catalogs/:catalogId", async (request) => {
    const { catalogId } = z.object({ catalogId: uuid }).parse(request.params);
    const body = z.object({ businessId: uuid }).parse(request.body ?? {});
    await requireBusinessPermission(pool, request, body.businessId, "business.update");
    const result = await pool.query(
      `DELETE FROM business_catalogs WHERE id=$1 AND business_id=$2 RETURNING id`,
      [catalogId, body.businessId],
    );
    if (!result.rowCount) throw new ApiError(404, "CATALOG_NOT_FOUND", "Catalog was not found.");
    return { data: { id: catalogId, deleted: true } };
  });

  app.post("/business/catalogs/:catalogId/sections", async (request, reply) => {
    const { catalogId } = z.object({ catalogId: uuid }).parse(request.params);
    const body = z
      .object({
        businessId: uuid,
        title: localized,
        sortOrder: z.number().int().optional(),
      })
      .parse(request.body);
    await requireBusinessPermission(pool, request, body.businessId, "business.update");
    const owned = (
      await pool.query(`SELECT id FROM business_catalogs WHERE id=$1 AND business_id=$2`, [
        catalogId,
        body.businessId,
      ])
    ).rows[0];
    if (!owned) throw new ApiError(404, "CATALOG_NOT_FOUND", "Catalog was not found.");

    const max = (
      await pool.query(
        `SELECT coalesce(max(sort_order),-1)+1 AS next FROM catalog_sections WHERE catalog_id=$1`,
        [catalogId],
      )
    ).rows[0].next;
    const row = (
      await pool.query(
        `INSERT INTO catalog_sections(catalog_id,title,sort_order)
         VALUES($1,$2::jsonb,$3) RETURNING *`,
        [catalogId, JSON.stringify(body.title), body.sortOrder ?? max],
      )
    ).rows[0];
    return reply.code(201).send({ data: row });
  });

  app.patch("/business/catalog-sections/:sectionId", async (request) => {
    const { sectionId } = z.object({ sectionId: uuid }).parse(request.params);
    const body = z
      .object({
        businessId: uuid,
        title: localized.optional(),
        sortOrder: z.number().int().optional(),
      })
      .parse(request.body);
    await requireBusinessPermission(pool, request, body.businessId, "business.update");
    const row = (
      await pool.query(
        `UPDATE catalog_sections s
            SET title=COALESCE($3::jsonb,s.title),
                sort_order=COALESCE($4,s.sort_order)
           FROM business_catalogs c
          WHERE s.id=$1 AND s.catalog_id=c.id AND c.business_id=$2
          RETURNING s.*`,
        [
          sectionId,
          body.businessId,
          body.title ? JSON.stringify(body.title) : null,
          body.sortOrder ?? null,
        ],
      )
    ).rows[0];
    if (!row) throw new ApiError(404, "CATALOG_SECTION_NOT_FOUND", "Section was not found.");
    return { data: row };
  });

  app.delete("/business/catalog-sections/:sectionId", async (request) => {
    const { sectionId } = z.object({ sectionId: uuid }).parse(request.params);
    const body = z.object({ businessId: uuid }).parse(request.body ?? {});
    await requireBusinessPermission(pool, request, body.businessId, "business.update");
    const result = await pool.query(
      `DELETE FROM catalog_sections s
        USING business_catalogs c
        WHERE s.id=$1 AND s.catalog_id=c.id AND c.business_id=$2
        RETURNING s.id`,
      [sectionId, body.businessId],
    );
    if (!result.rowCount) {
      throw new ApiError(404, "CATALOG_SECTION_NOT_FOUND", "Section was not found.");
    }
    return { data: { id: sectionId, deleted: true } };
  });

  app.post("/business/catalog-sections/:sectionId/items", async (request, reply) => {
    const { sectionId } = z.object({ sectionId: uuid }).parse(request.params);
    const body = z
      .object({
        businessId: uuid,
        title: localized,
        description: localized.optional(),
        priceMinor: z.number().int().nonnegative().nullable().optional(),
        currency: z.string().min(3).max(8).default("CNY"),
        tags: z.array(z.string()).default([]),
        isAvailable: z.boolean().default(true),
      })
      .parse(request.body);
    await requireBusinessPermission(pool, request, body.businessId, "business.update");

    const section = (
      await pool.query(
        `SELECT s.id
           FROM catalog_sections s
           JOIN business_catalogs c ON c.id=s.catalog_id
          WHERE s.id=$1 AND c.business_id=$2`,
        [sectionId, body.businessId],
      )
    ).rows[0];
    if (!section) throw new ApiError(404, "CATALOG_SECTION_NOT_FOUND", "Section was not found.");

    const max = (
      await pool.query(
        `SELECT coalesce(max(sort_order),-1)+1 AS next FROM catalog_items WHERE section_id=$1`,
        [sectionId],
      )
    ).rows[0].next;
    const row = (
      await pool.query(
        `INSERT INTO catalog_items(
           section_id,title,description,price_minor,currency,tags,is_available,sort_order
         ) VALUES($1,$2::jsonb,$3::jsonb,$4,$5,$6,$7,$8) RETURNING *`,
        [
          sectionId,
          JSON.stringify(body.title),
          JSON.stringify(body.description ?? {}),
          body.priceMinor ?? null,
          body.currency,
          body.tags,
          body.isAvailable,
          max,
        ],
      )
    ).rows[0];
    return reply.code(201).send({ data: row });
  });

  app.patch("/business/catalog-items/:itemId", async (request) => {
    const { itemId } = z.object({ itemId: uuid }).parse(request.params);
    const body = z
      .object({
        businessId: uuid,
        title: localized.optional(),
        description: localized.optional(),
        priceMinor: z.number().int().nonnegative().nullable().optional(),
        currency: z.string().min(3).max(8).optional(),
        tags: z.array(z.string()).optional(),
        isAvailable: z.boolean().optional(),
      })
      .parse(request.body);
    await requireBusinessPermission(pool, request, body.businessId, "business.update");

    const row = (
      await pool.query(
        `UPDATE catalog_items i
            SET title=COALESCE($3::jsonb,i.title),
                description=COALESCE($4::jsonb,i.description),
                price_minor=COALESCE($5,i.price_minor),
                currency=COALESCE($6,i.currency),
                tags=COALESCE($7,i.tags),
                is_available=COALESCE($8,i.is_available),
                updated_at=now()
           FROM catalog_sections s
           JOIN business_catalogs c ON c.id=s.catalog_id
          WHERE i.id=$1 AND i.section_id=s.id AND c.business_id=$2
        RETURNING i.*`,
        [
          itemId,
          body.businessId,
          body.title ? JSON.stringify(body.title) : null,
          body.description ? JSON.stringify(body.description) : null,
          body.priceMinor === undefined ? null : body.priceMinor,
          body.currency ?? null,
          body.tags ?? null,
          body.isAvailable ?? null,
        ],
      )
    ).rows[0];
    if (!row) throw new ApiError(404, "CATALOG_ITEM_NOT_FOUND", "Item was not found.");
    return { data: row };
  });

  app.delete("/business/catalog-items/:itemId", async (request) => {
    const { itemId } = z.object({ itemId: uuid }).parse(request.params);
    const body = z.object({ businessId: uuid }).parse(request.body ?? {});
    await requireBusinessPermission(pool, request, body.businessId, "business.update");
    const result = await pool.query(
      `DELETE FROM catalog_items i
        USING catalog_sections s, business_catalogs c
        WHERE i.id=$1 AND i.section_id=s.id AND s.catalog_id=c.id AND c.business_id=$2
        RETURNING i.id`,
      [itemId, body.businessId],
    );
    if (!result.rowCount) throw new ApiError(404, "CATALOG_ITEM_NOT_FOUND", "Item was not found.");
    return { data: { id: itemId, deleted: true } };
  });

  // Path A — AI photo extraction (only when OPENAI_API_KEY is set).
  app.post("/business/catalogs/:catalogId/analyze", async (request, reply) => {
    const auth = requireUser(request);
    const { catalogId } = z.object({ catalogId: uuid }).parse(request.params);
    const body = z
      .object({
        businessId: uuid,
        mediaIds: z.array(uuid).min(1).max(4),
        replace: z.boolean().default(true),
      })
      .parse(request.body);
    await requireBusinessPermission(pool, request, body.businessId, "business.update");

    if (!isCatalogAiConfigured()) {
      throw new ApiError(
        503,
        "CATALOG_AI_UNAVAILABLE",
        "AI extraction is off. Use manual entry or photo gallery instead.",
      );
    }

    const catalog = (
      await pool.query(`SELECT * FROM business_catalogs WHERE id=$1 AND business_id=$2`, [
        catalogId,
        body.businessId,
      ])
    ).rows[0];
    if (!catalog) throw new ApiError(404, "CATALOG_NOT_FOUND", "Catalog was not found.");

    const mediaRows = (
      await pool.query(
        `SELECT id, storage_key, mime_type
           FROM media
          WHERE id = ANY($1::uuid[])
            AND entity_type='CATALOG_SOURCE'
            AND entity_id=$2`,
        [body.mediaIds, catalogId],
      )
    ).rows;
    if (mediaRows.length === 0) {
      throw new ApiError(400, "CATALOG_AI_NO_IMAGES", "No valid catalog photos found for analysis.");
    }

    const job = (
      await pool.query(
        `INSERT INTO catalog_parse_jobs(catalog_id,business_id,status,source_media_ids,created_by)
         VALUES($1,$2,'RUNNING',$3,$4) RETURNING *`,
        [catalogId, body.businessId, body.mediaIds, auth.sub],
      )
    ).rows[0];

    try {
      const images = [];
      for (const row of mediaRows) {
        const mime = row.mime_type || "";
        if (!mime.startsWith("image/")) continue;
        const object = await getObjectBytes(row.storage_key);
        images.push({ mimeType: mime || object.contentType, bytes: object.bytes });
      }
      if (images.length === 0) {
        throw new ApiError(400, "CATALOG_AI_NO_IMAGES", "AI needs JPEG/PNG/WebP photos, not PDF/Word/Excel.");
      }
      const result = await extractCatalogFromImages({ kind: catalog.kind, images });
      if (body.replace) await replaceCatalogContents(catalogId, result.extracted);
      await pool.query(
        `UPDATE catalog_parse_jobs
            SET status='SUCCEEDED', model=$2, raw_response=$3::jsonb, finished_at=now()
          WHERE id=$1`,
        [job.id, result.model, JSON.stringify(result.raw)],
      );
      const tree = await loadCatalogTree(catalogId, { includeUnavailable: true });
      return reply.send({
        data: {
          jobId: job.id,
          mode: "ai_photo",
          model: result.model,
          catalog: tree,
          summary: {
            sections: result.extracted.sections.length,
            items: result.extracted.sections.reduce((n, s) => n + (s.items?.length ?? 0), 0),
          },
        },
      });
    } catch (error) {
      const message = error instanceof Error ? error.message : "AI extraction failed";
      await pool.query(
        `UPDATE catalog_parse_jobs
            SET status='FAILED', error_message=$2, finished_at=now()
          WHERE id=$1`,
        [job.id, message],
      );
      throw error;
    }
  });

  // Path B helper — attach photos without requiring AI (gallery / later analyze).
  app.get("/business/catalogs/:catalogId/full", async (request) => {
    const { catalogId } = z.object({ catalogId: uuid }).parse(request.params);
    const query = z.object({ businessId: uuid }).parse(request.query);
    await requireBusinessAccess(pool, request, query.businessId);
    const catalog = await loadCatalogTree(catalogId, { includeUnavailable: true });
    if (!catalog || catalog.business_id !== query.businessId) {
      throw new ApiError(404, "CATALOG_NOT_FOUND", "Catalog was not found.");
    }
    return {
      data: {
        ...catalog,
        displayTitle: pickLocalized(catalog.title),
        aiEnabled: isCatalogAiConfigured(),
      },
    };
  });
}
