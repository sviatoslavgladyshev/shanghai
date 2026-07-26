import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { pool } from "../../database/pool.js";

/**
 * Public discovery directory — commerce businesses customers can book,
 * message, claim coupons from, and view catalogs for.
 * IDs here are the same UUIDs used by business-web and Flutter platform APIs.
 */
export async function directoryRoutes(app: FastifyInstance) {
  app.get("/directory/businesses", async (request) => {
    const query = z
      .object({
        q: z.string().max(150).optional(),
        city: z.string().max(80).optional(),
        category: z.string().max(80).optional(),
        limit: z.coerce.number().int().min(1).max(100).default(50),
      })
      .parse(request.query);

    const values: unknown[] = [];
    const whereSql = `
      (b.status IS NULL OR lower(b.status::text) NOT IN ('deleted','suspended','rejected'))
    `;

    let filter = whereSql;
    if (query.q) {
      values.push(`%${query.q.trim()}%`);
      filter += ` AND (
        b.public_name ILIKE $${values.length}
        OR coalesce(b.description,'') ILIKE $${values.length}
        OR coalesce(b.category,'') ILIKE $${values.length}
        OR coalesce(b.city,'') ILIKE $${values.length}
        OR coalesce(b.address,'') ILIKE $${values.length}
      )`;
    }
    if (query.city) {
      values.push(`%${query.city.trim()}%`);
      filter += ` AND (
        coalesce(b.city,'') ILIKE $${values.length}
        OR coalesce(b.address,'') ILIKE $${values.length}
        OR coalesce(loc.address,'') ILIKE $${values.length}
        OR coalesce(loc.name,'') ILIKE $${values.length}
      )`;
    }
    if (query.category) {
      values.push(`%${query.category.trim()}%`);
      filter += ` AND coalesce(b.category,'') ILIKE $${values.length}`;
    }
    values.push(query.limit);

    const result = await pool.query(
      `WITH primary_loc AS (
         SELECT DISTINCT ON (business_id)
           business_id, id, name, address, capacity
         FROM business_locations
         WHERE deleted_at IS NULL
         ORDER BY business_id, created_at ASC
       )
       SELECT
         b.id,
         b.public_name AS name,
         b.category,
         b.city,
         b.address,
         b.description,
         b.phone,
         b.verification_state,
         b.status,
         loc.id AS location_id,
         loc.name AS location_name,
         loc.address AS location_address,
         (SELECT count(*)::int FROM services s
           WHERE s.business_id=b.id AND s.deleted_at IS NULL AND s.active IS DISTINCT FROM false) AS services_count,
         (SELECT count(*)::int FROM business_catalogs c
           WHERE c.business_id=b.id AND c.status='PUBLISHED') AS catalogs_count,
         (SELECT count(*)::int FROM coupons cp
           WHERE cp.business_id=b.id AND cp.active=true AND cp.status='ACTIVE'
             AND cp.expires_at > now()) AS coupons_count
       FROM businesses b
       LEFT JOIN primary_loc loc ON loc.business_id=b.id
       WHERE ${filter}
       ORDER BY b.created_at DESC
       LIMIT $${values.length}`,
      values,
    );

    return {
      data: result.rows.map((row) => ({
        id: row.id,
        name: row.name,
        category: row.category || "Бизнес",
        city: row.city || inferCity(row.address || row.location_address),
        address: row.address || row.location_address || "",
        locationName: row.location_name || null,
        description: row.description || "",
        phone: row.phone || null,
        verificationState: row.verification_state,
        status: row.status,
        servicesCount: row.services_count ?? 0,
        catalogsCount: row.catalogs_count ?? 0,
        couponsCount: row.coupons_count ?? 0,
        // Approximate Shanghai/Beijing coords when GPS missing — clients may override.
        latitude: approxLat(row.city || row.address || row.location_address),
        longitude: approxLng(row.city || row.address || row.location_address),
      })),
    };
  });

  app.get("/directory/businesses/:businessId", async (request) => {
    const { businessId } = z.object({ businessId: z.string().uuid() }).parse(request.params);
    const list = await pool.query(
      `SELECT b.id, b.public_name AS name, b.category, b.city, b.address, b.description,
              b.phone, b.verification_state, b.status,
              (SELECT count(*)::int FROM services s WHERE s.business_id=b.id AND s.deleted_at IS NULL) AS services_count,
              (SELECT count(*)::int FROM business_catalogs c WHERE c.business_id=b.id AND c.status='PUBLISHED') AS catalogs_count,
              (SELECT count(*)::int FROM coupons cp WHERE cp.business_id=b.id AND cp.active=true AND cp.status='ACTIVE' AND cp.expires_at>now()) AS coupons_count
         FROM businesses b
        WHERE b.id=$1`,
      [businessId],
    );
    const row = list.rows[0];
    if (!row) {
      return { data: null };
    }
    const locations = await pool.query(
      `SELECT id, name, address FROM business_locations
        WHERE business_id=$1 AND deleted_at IS NULL ORDER BY created_at`,
      [businessId],
    );
    return {
      data: {
        id: row.id,
        name: row.name,
        category: row.category || "Бизнес",
        city: row.city || inferCity(row.address),
        address: row.address || "",
        description: row.description || "",
        phone: row.phone || null,
        verificationState: row.verification_state,
        status: row.status,
        servicesCount: row.services_count ?? 0,
        catalogsCount: row.catalogs_count ?? 0,
        couponsCount: row.coupons_count ?? 0,
        locations: locations.rows,
        latitude: approxLat(row.city || row.address),
        longitude: approxLng(row.city || row.address),
      },
    };
  });

  app.get("/directory/facets", async () => {
    const cities = await pool.query(
      `SELECT coalesce(nullif(trim(b.city), ''), 'Другой город') AS value,
              count(*)::int AS count
         FROM businesses b
        WHERE (b.status IS NULL OR lower(b.status::text) NOT IN ('deleted','suspended','rejected'))
        GROUP BY 1
        ORDER BY count DESC, value ASC
        LIMIT 40`,
    );
    const categories = await pool.query(
      `SELECT coalesce(nullif(trim(b.category), ''), 'Бизнес') AS value,
              count(*)::int AS count
         FROM businesses b
        WHERE (b.status IS NULL OR lower(b.status::text) NOT IN ('deleted','suspended','rejected'))
        GROUP BY 1
        ORDER BY count DESC, value ASC
        LIMIT 40`,
    );
    return {
      data: {
        cities: cities.rows.map((r) => ({ name: r.value, count: r.count })),
        categories: categories.rows.map((r) => ({ name: r.value, count: r.count })),
      },
    };
  });
}

function inferCity(address?: string | null) {
  const text = (address || "").toLowerCase();
  if (text.includes("上海") || text.includes("shanghai") || text.includes("шанхай")) return "Шанхай";
  if (text.includes("北京") || text.includes("beijing") || text.includes("пекин")) return "Пекин";
  if (text.includes("深圳") || text.includes("shenzhen") || text.includes("шэньчжэнь")) return "Шэньчжэнь";
  if (text.includes("广州") || text.includes("guangzhou") || text.includes("гуанчжоу")) return "Гуанчжоу";
  if (text.includes("成都") || text.includes("chengdu") || text.includes("чэнду")) return "Чэнду";
  return "Шанхай";
}

function approxLat(cityOrAddress?: string | null) {
  const city = inferCity(cityOrAddress);
  switch (city) {
    case "Пекин":
      return 39.9042;
    case "Шэньчжэнь":
      return 22.5431;
    case "Гуанчжоу":
      return 23.1291;
    case "Чэнду":
      return 30.5728;
    default:
      return 31.2304;
  }
}

function approxLng(cityOrAddress?: string | null) {
  const city = inferCity(cityOrAddress);
  switch (city) {
    case "Пекин":
      return 116.4074;
    case "Шэньчжэнь":
      return 114.0579;
    case "Гуанчжоу":
      return 113.2644;
    case "Чэнду":
      return 104.0668;
    default:
      return 121.4737;
  }
}
