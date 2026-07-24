import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { pool } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";

const listQuery = z.object({
  q: z.string().max(150).optional(),
  city: z.string().max(80).optional(),
  category: z.string().max(80).optional(),
  lat: z.coerce.number().min(-90).max(90).optional(),
  lng: z.coerce.number().min(-180).max(180).optional(),
  radiusMeters: z.coerce.number().int().min(100).max(50_000).default(10_000),
  limit: z.coerce.number().int().min(1).max(50).default(20),
  cursor: z.string().uuid().optional()
});

export async function placeRoutes(app: FastifyInstance): Promise<void> {
  app.get("/", async (request) => {
    const query = listQuery.parse(request.query);
    const values: unknown[] = [];
    const where = ["p.publication_state='PUBLISHED'"];
    if (query.q) {
      values.push(`%${query.q.toLowerCase()}%`);
      where.push(`(p.search_text ILIKE $${values.length} OR EXISTS
        (SELECT 1 FROM unnest(p.aliases) a WHERE a ILIKE $${values.length}))`);
    }
    if (query.city) {
      values.push(query.city);
      where.push(`p.city=$${values.length}`);
    }
    if (query.cursor) {
      values.push(query.cursor);
      where.push(`p.id>$${values.length}`);
    }
    let distance = "NULL::double precision";
    if (query.lat !== undefined && query.lng !== undefined) {
      values.push(query.lng, query.lat, query.radiusMeters);
      const n = values.length;
      where.push(`ST_DWithin(p.location,ST_SetSRID(ST_MakePoint($${n - 2},$${n - 1}),4326)::geography,$${n})`);
      distance = `ST_Distance(p.location,ST_SetSRID(ST_MakePoint($${n - 2},$${n - 1}),4326)::geography)`;
    }
    values.push(query.limit + 1);
    const result = await pool.query(
      `SELECT p.id,p.name_zh,p.name_ru,p.name_en,p.address_zh,p.address_ru,
        p.latitude,p.longitude,p.city,p.district,p.price_level,p.rating,p.review_count,
        ${distance} AS distance_meters
       FROM places p WHERE ${where.join(" AND ")}
       ORDER BY ${query.q ? "similarity(p.search_text,lower($" + (values.findIndex(v => typeof v === "string" && String(v).startsWith("%")) + 1) + ")) DESC," : ""}
       p.id LIMIT $${values.length}`,
      values
    );
    const hasMore = result.rows.length > query.limit;
    const items = result.rows.slice(0, query.limit);
    return { data: items, pagination: { nextCursor: hasMore ? items.at(-1)?.id : null } };
  });

  app.get("/map", async (request) => {
    const q = z.object({
      west: z.coerce.number(), south: z.coerce.number(), east: z.coerce.number(), north: z.coerce.number(),
      zoom: z.coerce.number().int().min(3).max(22), limit: z.coerce.number().int().min(1).max(500).default(200)
    }).parse(request.query);
    if (q.east - q.west > 5 || q.north - q.south > 5) {
      throw new ApiError(400, "MAP_AREA_TOO_LARGE", "Requested map area is too large.");
    }
    const result = await pool.query(
      `SELECT id,name_zh,name_ru,latitude,longitude,category_ids,rating
       FROM (SELECT p.*,ARRAY(SELECT category_id FROM place_categories WHERE place_id=p.id) category_ids
       FROM places p WHERE publication_state='PUBLISHED' AND
       location::geometry && ST_MakeEnvelope($1,$2,$3,$4,4326)) p LIMIT $5`,
      [q.west, q.south, q.east, q.north, q.limit]
    );
    return { data: result.rows, meta: { clusterReady: true, zoom: q.zoom } };
  });

  app.get("/:placeId", async (request) => {
    const { placeId } = z.object({ placeId: z.string().uuid() }).parse(request.params);
    const result = await pool.query(
      `SELECT p.*,COALESCE(json_agg(c.*) FILTER(WHERE c.id IS NOT NULL),'[]') categories
       FROM places p LEFT JOIN place_categories pc ON pc.place_id=p.id
       LEFT JOIN categories c ON c.id=pc.category_id WHERE p.id=$1 GROUP BY p.id`,
      [placeId]
    );
    if (!result.rows[0]) throw new ApiError(404, "PLACE_NOT_FOUND", "The requested place was not found.");
    return { data: result.rows[0] };
  });
}
