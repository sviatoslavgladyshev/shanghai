import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { pool, inTransaction } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";
import { resolveNearestMetroName } from "../../lib/business-metro.js";
import { translateChinesePlaceText } from "../../lib/place-translate.js";
import { config } from "../../config.js";
import {
  requireBusinessPermission,
} from "../commerce/support.js";
import { requireUser } from "../../plugins/auth.js";

const uuid = z.string().uuid();
const localized = z.record(z.string(), z.string());

async function syncBusinessMetroFromCoords(
  businessId: string,
  latitude: number | null | undefined,
  longitude: number | null | undefined,
) {
  if (
    latitude == null ||
    longitude == null ||
    !Number.isFinite(latitude) ||
    !Number.isFinite(longitude)
  ) {
    return;
  }
  const metroZh = await resolveNearestMetroName(latitude, longitude);
  if (!metroZh) return;
  const metro =
    (await translateChinesePlaceText(metroZh, "metro")) ?? metroZh;
  await pool.query(
    `UPDATE businesses SET
       metro=$2,
       latitude=COALESCE(latitude,$3),
       longitude=COALESCE(longitude,$4),
       updated_at=now()
     WHERE id=$1`,
    [businessId, metro, latitude, longitude],
  );
}

const serviceBody = z.object({
  businessId: uuid,
  name: z.union([z.string().min(1).max(200), localized]),
  description: z.union([z.string().max(4000), localized]).optional(),
  durationMinutes: z.number().int().min(5).max(1440),
  bufferBeforeMinutes: z.number().int().min(0).max(240).default(0),
  bufferAfterMinutes: z.number().int().min(0).max(240).default(0),
  priceMinor: z.number().int().min(0),
  currency: z.string().length(3).default("CNY"),
  maximumParticipants: z.number().int().min(1).max(500).default(1),
  requiresStaff: z.boolean().default(false),
  active: z.boolean().default(true),
  locationIds: z.array(uuid).min(1),
});

const locationBody = z.object({
  businessId: uuid,
  name: z.string().min(1).max(200),
  address: z.string().min(1).max(500),
  timezone: z.string().min(1).max(80).default("Asia/Shanghai"),
  capacity: z.number().int().min(1).max(10000).optional(),
  slotIntervalMinutes: z.number().int().min(5).max(240).default(30),
  advanceBookingMinutes: z.number().int().min(0).max(10080).default(60),
  maxAdvanceDays: z.number().int().min(1).max(730).default(90),
  active: z.boolean().default(true),
  latitude: z.number().min(-90).max(90).optional().nullable(),
  longitude: z.number().min(-180).max(180).optional().nullable(),
  amapPlaceId: z.string().min(1).max(64).optional().nullable(),
});

const scheduleDay = z.object({
  weekday: z.number().int().min(0).max(6),
  closed: z.boolean().default(false),
  opensAt: z.string().regex(/^\d{2}:\d{2}(:\d{2})?$/).optional(),
  closesAt: z.string().regex(/^\d{2}:\d{2}(:\d{2})?$/).optional(),
  capacity: z.number().int().min(1).optional(),
});

function asLocalized(
  value: string | Record<string, string> | undefined,
  fallback: Record<string, string> = {},
) {
  if (!value) return fallback;
  if (typeof value === "string") return { ru: value, en: value };
  return value;
}

function mapService(row: Record<string, unknown>, locationIds: string[] = []) {
  return {
    id: row.id,
    businessId: row.business_id,
    name: row.name,
    description: row.description,
    durationMinutes: row.duration_minutes,
    bufferBeforeMinutes: row.buffer_before_minutes,
    bufferAfterMinutes: row.buffer_after_minutes,
    priceMinor: Number(row.price_minor ?? 0),
    currency: row.currency,
    maximumParticipants: row.maximum_participants,
    requiresStaff: row.requires_staff,
    active: row.active,
    deletedAt: row.deleted_at,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
    locationIds,
  };
}

function mapLocation(row: Record<string, unknown>) {
  return {
    id: row.id,
    businessId: row.business_id,
    name: row.name,
    address: row.address,
    timezone: row.timezone,
    capacity: row.capacity,
    slotIntervalMinutes: row.slot_interval_minutes,
    advanceBookingMinutes: row.advance_booking_minutes,
    maxAdvanceDays: row.max_advance_days,
    active: row.active,
    latitude: row.latitude == null ? null : Number(row.latitude),
    longitude: row.longitude == null ? null : Number(row.longitude),
    amapPlaceId: row.amap_place_id ?? null,
    deletedAt: row.deleted_at,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

async function loadServiceLocationIds(serviceId: string) {
  const result = await pool.query<{ location_id: string }>(
    `SELECT location_id FROM service_locations WHERE service_id=$1`,
    [serviceId],
  );
  return result.rows.map((row) => row.location_id);
}

async function assertLocationsBelong(
  businessId: string,
  locationIds: string[],
) {
  if (!locationIds.length) return;
  const result = await pool.query<{ id: string }>(
    `SELECT id FROM business_locations
      WHERE business_id=$1 AND deleted_at IS NULL AND id = ANY($2::uuid[])`,
    [businessId, locationIds],
  );
  if (result.rowCount !== locationIds.length) {
    throw new ApiError(
      422,
      "LOCATION_INVALID",
      "One or more locations do not belong to this business.",
    );
  }
}

export async function businessInventoryRoutes(app: FastifyInstance) {
  // ─── Services ────────────────────────────────────────────────────────────
  app.get("/business/services", async (request) => {
    const query = z
      .object({
        businessId: uuid,
        includeInactive: z
          .union([z.literal("true"), z.literal("false")])
          .optional(),
      })
      .parse(request.query);
    await requireBusinessPermission(
      pool,
      request,
      query.businessId,
      "business.read",
    );
    const includeInactive = query.includeInactive === "true";
    const result = await pool.query(
      `SELECT s.*
         FROM services s
        WHERE s.business_id=$1
          AND s.deleted_at IS NULL
          AND ($2 OR s.active)
        ORDER BY s.created_at DESC`,
      [query.businessId, includeInactive],
    );
    const data = [];
    for (const row of result.rows) {
      const locationIds = await loadServiceLocationIds(String(row.id));
      data.push(mapService(row, locationIds));
    }
    return { data };
  });

  app.post("/business/services", async (request, reply) => {
    const body = serviceBody.parse(request.body);
    await requireBusinessPermission(
      pool,
      request,
      body.businessId,
      "business.update",
    );
    await assertLocationsBelong(body.businessId, body.locationIds);
    const name = asLocalized(body.name);
    const description = asLocalized(body.description, {});
    const created = await inTransaction(async (client) => {
      const row = (
        await client.query(
          `INSERT INTO services(
             business_id,name,description,duration_minutes,buffer_before_minutes,
             buffer_after_minutes,price_minor,currency,maximum_participants,
             requires_staff,active
           ) VALUES($1,$2::jsonb,$3::jsonb,$4,$5,$6,$7,$8,$9,$10,$11)
           RETURNING *`,
          [
            body.businessId,
            JSON.stringify(name),
            JSON.stringify(description),
            body.durationMinutes,
            body.bufferBeforeMinutes,
            body.bufferAfterMinutes,
            body.priceMinor,
            body.currency.toUpperCase(),
            body.maximumParticipants,
            body.requiresStaff,
            body.active,
          ],
        )
      ).rows[0];
      for (const locationId of body.locationIds) {
        await client.query(
          `INSERT INTO service_locations(service_id,location_id) VALUES($1,$2)`,
          [row.id, locationId],
        );
      }
      return row;
    });
    return reply.code(201).send({
      data: mapService(created, body.locationIds),
    });
  });

  app.patch("/business/services/:serviceId", async (request) => {
    const { serviceId } = z.object({ serviceId: uuid }).parse(request.params);
    const body = serviceBody.partial().extend({ businessId: uuid }).parse(request.body);
    await requireBusinessPermission(
      pool,
      request,
      body.businessId,
      "business.update",
    );
    if (body.locationIds) {
      await assertLocationsBelong(body.businessId, body.locationIds);
    }
    const existing = (
      await pool.query(
        `SELECT * FROM services WHERE id=$1 AND business_id=$2 AND deleted_at IS NULL`,
        [serviceId, body.businessId],
      )
    ).rows[0];
    if (!existing) {
      throw new ApiError(404, "SERVICE_NOT_FOUND", "Service was not found.");
    }

    const updated = await inTransaction(async (client) => {
      const row = (
        await client.query(
          `UPDATE services SET
             name=COALESCE($3::jsonb,name),
             description=COALESCE($4::jsonb,description),
             duration_minutes=COALESCE($5,duration_minutes),
             buffer_before_minutes=COALESCE($6,buffer_before_minutes),
             buffer_after_minutes=COALESCE($7,buffer_after_minutes),
             price_minor=COALESCE($8,price_minor),
             currency=COALESCE($9,currency),
             maximum_participants=COALESCE($10,maximum_participants),
             requires_staff=COALESCE($11,requires_staff),
             active=COALESCE($12,active),
             updated_at=now()
           WHERE id=$1 AND business_id=$2
           RETURNING *`,
          [
            serviceId,
            body.businessId,
            body.name ? JSON.stringify(asLocalized(body.name)) : null,
            body.description !== undefined
              ? JSON.stringify(asLocalized(body.description, {}))
              : null,
            body.durationMinutes ?? null,
            body.bufferBeforeMinutes ?? null,
            body.bufferAfterMinutes ?? null,
            body.priceMinor ?? null,
            body.currency?.toUpperCase() ?? null,
            body.maximumParticipants ?? null,
            body.requiresStaff ?? null,
            body.active ?? null,
          ],
        )
      ).rows[0];

      if (body.locationIds) {
        await client.query(`DELETE FROM service_locations WHERE service_id=$1`, [
          serviceId,
        ]);
        for (const locationId of body.locationIds) {
          await client.query(
            `INSERT INTO service_locations(service_id,location_id) VALUES($1,$2)`,
            [serviceId, locationId],
          );
        }
      }
      return row;
    });

    const locationIds =
      body.locationIds ?? (await loadServiceLocationIds(serviceId));
    return { data: mapService(updated, locationIds) };
  });

  app.post("/business/services/:serviceId/archive", async (request) => {
    const { serviceId } = z.object({ serviceId: uuid }).parse(request.params);
    const body = z.object({ businessId: uuid }).parse(request.body ?? {});
    await requireBusinessPermission(
      pool,
      request,
      body.businessId,
      "business.update",
    );
    const result = await pool.query(
      `UPDATE services
          SET active=false, deleted_at=now(), updated_at=now()
        WHERE id=$1 AND business_id=$2 AND deleted_at IS NULL
        RETURNING *`,
      [serviceId, body.businessId],
    );
    if (!result.rowCount) {
      throw new ApiError(404, "SERVICE_NOT_FOUND", "Service was not found.");
    }
    return { data: mapService(result.rows[0], await loadServiceLocationIds(serviceId)) };
  });

  // ─── AMap place search / map config ──────────────────────────────────────
  app.get("/business/amap/map-config", async (request) => {
    requireUser(request);
    return {
      data: {
        enabled: Boolean(config.AMAP_WEB_KEY),
        webKey: config.AMAP_WEB_KEY ?? null,
        securityCode: config.AMAP_SECURITY_CODE ?? null,
        searchEnabled: Boolean(config.AMAP_SERVER_KEY),
      },
    };
  });

  // Search / POI / import: business-amap-import routes.

  // ─── Locations ───────────────────────────────────────────────────────────
  app.get("/business/locations", async (request) => {
    const query = z
      .object({
        businessId: uuid,
        includeInactive: z
          .union([z.literal("true"), z.literal("false")])
          .optional(),
      })
      .parse(request.query);
    await requireBusinessPermission(
      pool,
      request,
      query.businessId,
      "business.read",
    );
    const includeInactive = query.includeInactive === "true";
    const result = await pool.query(
      `SELECT *
         FROM business_locations
        WHERE business_id=$1
          AND deleted_at IS NULL
          AND ($2 OR active)
        ORDER BY created_at DESC`,
      [query.businessId, includeInactive],
    );
    return { data: result.rows.map(mapLocation) };
  });

  app.post("/business/locations", async (request, reply) => {
    const body = locationBody.parse(request.body);
    await requireBusinessPermission(
      pool,
      request,
      body.businessId,
      "business.update",
    );
    const row = (
      await pool.query(
        `INSERT INTO business_locations(
           business_id,name,timezone,address,capacity,slot_interval_minutes,
           advance_booking_minutes,max_advance_days,active,
           latitude,longitude,amap_place_id
         ) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12)
         RETURNING *`,
        [
          body.businessId,
          body.name,
          body.timezone,
          body.address,
          body.capacity ?? null,
          body.slotIntervalMinutes,
          body.advanceBookingMinutes,
          body.maxAdvanceDays,
          body.active,
          body.latitude ?? null,
          body.longitude ?? null,
          body.amapPlaceId ?? null,
        ],
      )
    ).rows[0];
    await syncBusinessMetroFromCoords(
      body.businessId,
      body.latitude,
      body.longitude,
    );
    return reply.code(201).send({ data: mapLocation(row) });
  });

  app.patch("/business/locations/:locationId", async (request) => {
    const { locationId } = z.object({ locationId: uuid }).parse(request.params);
    const body = locationBody.partial().extend({ businessId: uuid }).parse(request.body);
    await requireBusinessPermission(
      pool,
      request,
      body.businessId,
      "business.update",
    );
    const row = (
      await pool.query(
        `UPDATE business_locations SET
           name=COALESCE($3,name),
           address=COALESCE($4,address),
           timezone=COALESCE($5,timezone),
           capacity=COALESCE($6,capacity),
           slot_interval_minutes=COALESCE($7,slot_interval_minutes),
           advance_booking_minutes=COALESCE($8,advance_booking_minutes),
           max_advance_days=COALESCE($9,max_advance_days),
           active=COALESCE($10,active),
           latitude=COALESCE($11,latitude),
           longitude=COALESCE($12,longitude),
           amap_place_id=COALESCE($13,amap_place_id),
           updated_at=now()
         WHERE id=$1 AND business_id=$2 AND deleted_at IS NULL
         RETURNING *`,
        [
          locationId,
          body.businessId,
          body.name ?? null,
          body.address ?? null,
          body.timezone ?? null,
          body.capacity ?? null,
          body.slotIntervalMinutes ?? null,
          body.advanceBookingMinutes ?? null,
          body.maxAdvanceDays ?? null,
          body.active ?? null,
          body.latitude ?? null,
          body.longitude ?? null,
          body.amapPlaceId ?? null,
        ],
      )
    ).rows[0];
    if (!row) {
      throw new ApiError(404, "LOCATION_NOT_FOUND", "Location was not found.");
    }
    const lat =
      body.latitude ??
      (row.latitude == null ? null : Number(row.latitude));
    const lng =
      body.longitude ??
      (row.longitude == null ? null : Number(row.longitude));
    if (body.latitude != null || body.longitude != null) {
      await syncBusinessMetroFromCoords(body.businessId, lat, lng);
    }
    return { data: mapLocation(row) };
  });

  app.post("/business/locations/:locationId/archive", async (request) => {
    const { locationId } = z.object({ locationId: uuid }).parse(request.params);
    const body = z.object({ businessId: uuid }).parse(request.body ?? {});
    await requireBusinessPermission(
      pool,
      request,
      body.businessId,
      "business.update",
    );
    const result = await pool.query(
      `UPDATE business_locations
          SET active=false, deleted_at=now(), updated_at=now()
        WHERE id=$1 AND business_id=$2 AND deleted_at IS NULL
        RETURNING *`,
      [locationId, body.businessId],
    );
    if (!result.rowCount) {
      throw new ApiError(404, "LOCATION_NOT_FOUND", "Location was not found.");
    }
    return { data: mapLocation(result.rows[0]) };
  });

  app.get("/business/locations/:locationId/schedules", async (request) => {
    const { locationId } = z.object({ locationId: uuid }).parse(request.params);
    const query = z.object({ businessId: uuid }).parse(request.query);
    await requireBusinessPermission(
      pool,
      request,
      query.businessId,
      "business.read",
    );
    const owned = (
      await pool.query(
        `SELECT id FROM business_locations WHERE id=$1 AND business_id=$2 AND deleted_at IS NULL`,
        [locationId, query.businessId],
      )
    ).rows[0];
    if (!owned) {
      throw new ApiError(404, "LOCATION_NOT_FOUND", "Location was not found.");
    }
    const result = await pool.query(
      `SELECT id, weekday, opens_at AS "opensAt", closes_at AS "closesAt", capacity
         FROM business_schedules
        WHERE location_id=$1
        ORDER BY weekday, opens_at`,
      [locationId],
    );
    return { data: result.rows };
  });

  app.put("/business/locations/:locationId/schedules", async (request) => {
    const { locationId } = z.object({ locationId: uuid }).parse(request.params);
    const body = z
      .object({
        businessId: uuid,
        days: z.array(scheduleDay).max(14),
      })
      .parse(request.body);
    await requireBusinessPermission(
      pool,
      request,
      body.businessId,
      "business.update",
    );
    const owned = (
      await pool.query(
        `SELECT id FROM business_locations WHERE id=$1 AND business_id=$2 AND deleted_at IS NULL`,
        [locationId, body.businessId],
      )
    ).rows[0];
    if (!owned) {
      throw new ApiError(404, "LOCATION_NOT_FOUND", "Location was not found.");
    }

    const data = await inTransaction(async (client) => {
      await client.query(`DELETE FROM business_schedules WHERE location_id=$1`, [
        locationId,
      ]);
      const inserted = [];
      for (const day of body.days) {
        if (day.closed || !day.opensAt || !day.closesAt) continue;
        const row = (
          await client.query(
            `INSERT INTO business_schedules(location_id,weekday,opens_at,closes_at,capacity)
             VALUES($1,$2,$3::time,$4::time,$5)
             RETURNING id, weekday, opens_at AS "opensAt", closes_at AS "closesAt", capacity`,
            [
              locationId,
              day.weekday,
              day.opensAt.length === 5 ? `${day.opensAt}:00` : day.opensAt,
              day.closesAt.length === 5 ? `${day.closesAt}:00` : day.closesAt,
              day.capacity ?? null,
            ],
          )
        ).rows[0];
        inserted.push(row);
      }
      return inserted;
    });
    return { data };
  });
}
