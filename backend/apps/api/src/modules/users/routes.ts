import type { FastifyInstance } from "fastify";
import type { PoolClient } from "pg";
import { z } from "zod";
import { pool, inTransaction } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";
import { CognitoIdentityProviderClient, GetUserCommand } from "@aws-sdk/client-cognito-identity-provider";
import { config } from "../../config.js";
import { createDownload, createUpload, assertOwnedPendingUploadKey, PENDING_UPLOAD_KEY_PATTERN, verifyUpload } from "../../providers/storage.js";

const cognito = new CognitoIdentityProviderClient({ region: config.S3_REGION });
const allowedAvatarTypes = new Set(["image/jpeg", "image/png", "image/webp"]);
const maxAvatarBytes = 5 * 1024 * 1024;

async function avatarUrlForKey(key: string | null | undefined): Promise<string | null> {
  if (!key) return null;
  return createDownload(key);
}

function looksLikeUuid(value: string) {
  return /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(
    value.trim(),
  );
}

/** Names derived from email / Cognito usernames — never treat as a real person name. */
function looksLikePlaceholderName(value: string, email?: string | null) {
  const v = value.trim();
  if (!v) return true;
  if (looksLikeUuid(v)) return true;
  if (v.includes("@")) return true;
  const emailLocal = email?.includes("@")
    ? email.split("@")[0]?.trim().toLowerCase()
    : "";
  if (emailLocal && v.toLowerCase() === emailLocal) return true;
  // Opaque Cognito-style usernames (e.g. sztgxqrq6x) — letters+digits, no spaces.
  if (/^[a-z0-9]{8,14}$/.test(v) && /\d/.test(v)) return true;
  return false;
}

/** First token is the display/first name; the rest is last name. */
function splitPersonName(fullName: string): { firstName: string; lastName: string } {
  const parts = fullName.trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return { firstName: "", lastName: "" };
  if (parts.length === 1) return { firstName: parts[0]!, lastName: "" };
  return { firstName: parts[0]!, lastName: parts.slice(1).join(" ") };
}

function preferredDisplayName(parts: {
  stored?: string | null;
  cognitoName?: string;
  email?: string;
  username?: string;
}) {
  const cognitoName = parts.cognitoName?.trim() || "";
  if (cognitoName && !looksLikePlaceholderName(cognitoName, parts.email)) {
    // Social providers send "First Last" — display name is the first name only.
    return splitPersonName(cognitoName).firstName;
  }
  const stored = parts.stored?.trim() || "";
  if (stored && !looksLikePlaceholderName(stored, parts.email)) {
    // Legacy rows may still hold a full name in display_name.
    return splitPersonName(stored).firstName;
  }
  // Never invent a name from the email address — ask during onboarding instead.
  return "";
}

function preferredLastName(parts: {
  stored?: string | null;
  cognitoName?: string;
  storedDisplayName?: string | null;
  email?: string;
}) {
  const stored = parts.stored?.trim() || "";
  if (stored) return stored;
  const cognitoName = parts.cognitoName?.trim() || "";
  if (cognitoName && !looksLikePlaceholderName(cognitoName, parts.email)) {
    return splitPersonName(cognitoName).lastName;
  }
  const storedDisplay = parts.storedDisplayName?.trim() || "";
  if (
    storedDisplay &&
    !looksLikePlaceholderName(storedDisplay, parts.email) &&
    storedDisplay.includes(" ")
  ) {
    return splitPersonName(storedDisplay).lastName;
  }
  return "";
}

/**
 * Cognito email is authoritative for the current sub. After Cognito wipe /
 * re-signup the old DB row may still hold the email — free it and retire that
 * identity. Do NOT migrate memberships: a new Cognito account must onboard
 * fresh instead of inheriting orphaned businesses.
 */
async function syncProfileEmail(params: {
  userId: string;
  email: string;
  displayName: string;
  lastName: string;
  emailVerified: string | undefined;
}) {
  await inTransaction(async (client) => {
    const stale = await client.query<{ id: string }>(
      `SELECT id FROM users WHERE email = $1::citext AND id <> $2`,
      [params.email, params.userId],
    );

    for (const row of stale.rows) {
      await retireUserAccount(client, row.id);
    }

    const firstName =
      params.displayName.trim() &&
      !looksLikePlaceholderName(params.displayName, params.email)
        ? params.displayName.trim()
        : "";
    const lastName = params.lastName.trim();

    await client.query(
      `UPDATE users SET email=$2::citext,
          display_name = CASE
            WHEN coalesce(nullif(trim(display_name), ''), '') = ''
              OR display_name ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
              OR display_name ILIKE '%@%'
              OR lower(display_name) = lower(split_part($2::text, '@', 1))
              OR (display_name ~ '^[a-z0-9]{8,14}$' AND display_name ~ '[0-9]')
            THEN coalesce(nullif(trim($3::text), ''), display_name)
            ELSE display_name
          END,
          last_name = CASE
            WHEN coalesce(nullif(trim(last_name), ''), '') = ''
            THEN coalesce(nullif(trim($5::text), ''), last_name)
            ELSE last_name
          END,
          email_verified_at=CASE WHEN $4::text='true' THEN coalesce(email_verified_at,now()) ELSE email_verified_at END,
          deleted_at=NULL,
          updated_at=now()
        WHERE id=$1::uuid`,
      [
        params.userId,
        params.email,
        firstName,
        params.emailVerified ?? "",
        lastName,
      ],
    );
  });
}

/** Soft-delete owned businesses, drop memberships, release email. */
async function retireUserAccount(client: PoolClient, userId: string) {
  // Mark businesses DELETED where this user is an active owner (last-owner trigger
  // allows DELETE of memberships once the business itself is no longer ACTIVE).
  await client.query(
    `UPDATE businesses
        SET status = 'DELETED', updated_at = now()
      WHERE status = 'ACTIVE'
        AND id IN (
          SELECT business_id FROM business_memberships
           WHERE user_id = $1 AND business_role = 'owner' AND status = 'active'
        )`,
    [userId],
  );
  await client.query(`DELETE FROM business_memberships WHERE user_id = $1`, [
    userId,
  ]);
  await client.query(
    `UPDATE users
        SET email = lower(id::text) || '@released.local',
            deleted_at = coalesce(deleted_at, now()),
            updated_at = now()
      WHERE id = $1`,
    [userId],
  );
}

/**
 * Collapse duplicate ACTIVE businesses left by earlier reclaim/migration bugs.
 * When the same owner has multiple ACTIVE businesses with the same name, retire
 * the whole duplicate group so the user returns to onboarding instead of a
 * cluttered switcher.
 */
async function dedupeOwnedBusinesses(userId: string) {
  await pool.query(
    `WITH owned AS (
       SELECT b.id, lower(b.public_name) AS name_key
         FROM businesses b
         JOIN business_memberships bm ON bm.business_id = b.id
        WHERE bm.user_id = $1
          AND bm.business_role = 'owner'
          AND bm.status = 'active'
          AND b.status = 'ACTIVE'
     ),
     duplicate_names AS (
       SELECT name_key
         FROM owned
        GROUP BY name_key
       HAVING count(*) > 1
     )
     UPDATE businesses b
        SET status = 'DELETED', updated_at = now()
       FROM owned o
       JOIN duplicate_names d ON d.name_key = o.name_key
      WHERE b.id = o.id`,
    [userId],
  );
}

export async function userRoutes(app: FastifyInstance): Promise<void> {
  app.get("/me", async (request) => {
    const auth = requireUser(request);
    const accessToken = request.headers.authorization?.slice(7);
    let attributes: Record<string, string | undefined> = {};
    if (accessToken) {
      try {
        const cognitoProfile = await cognito.send(
          new GetUserCommand({ AccessToken: accessToken }),
        );
        attributes = Object.fromEntries(
          (cognitoProfile.UserAttributes ?? []).map((attribute) => [
            attribute.Name,
            attribute.Value,
          ]),
        );
      } catch (error) {
        const name = error instanceof Error ? error.name : "";
        // JWT can still verify after Cognito user deletion; GetUser is authoritative.
        if (
          name === "UserNotFoundException" ||
          name === "NotAuthorizedException"
        ) {
          throw new ApiError(
            401,
            "AUTH_REQUIRED",
            "Your session is no longer valid. Please sign in again.",
          );
        }
        throw error;
      }
    }
    if (attributes.email) {
      const fromCognito = attributes.name
        ? splitPersonName(attributes.name)
        : { firstName: "", lastName: "" };
      await syncProfileEmail({
        userId: auth.sub,
        email: attributes.email,
        displayName: fromCognito.firstName,
        lastName: fromCognito.lastName,
        emailVerified: attributes.email_verified,
      });
    }
    await dedupeOwnedBusinesses(auth.sub);
    const result = await pool.query(
      `SELECT id,email,display_name,last_name,preferred_language,avatar_key,destination_city,
              interested_categories,onboarding_completed_at
         FROM users WHERE id=$1 AND deleted_at IS NULL`,
      [auth.sub],
    );
    const memberships = await pool.query(
      `SELECT b.id AS "businessId",b.public_name AS "businessName",
              bm.business_role AS role,bm.status,
              b.verification_state AS "verificationState",
              b.claim_status AS "claimStatus",
              b.logo_key AS "logoKey"
         FROM business_memberships bm JOIN businesses b ON b.id=bm.business_id
        WHERE bm.user_id=$1 AND bm.status='active' AND b.status='ACTIVE'
        ORDER BY b.public_name,b.id`,
      [auth.sub],
    );
    const membershipRows = await Promise.all(
      memberships.rows.map(async (row) => {
        const logoKey = row.logoKey as string | null;
        const logoUrl = logoKey ? await avatarUrlForKey(logoKey) : null;
        return { ...row, logoUrl };
      }),
    );
    const user = result.rows[0];
    const avatarKey = user?.avatar_key ?? null;
    const avatarUrl =
      (await avatarUrlForKey(avatarKey)) ?? attributes.picture ?? null;
    const displayName = preferredDisplayName({
      stored: user?.display_name,
      cognitoName: attributes.name,
      email: attributes.email ?? user?.email,
      username: auth.username,
    });
    const lastName = preferredLastName({
      stored: user?.last_name,
      cognitoName: attributes.name,
      storedDisplayName: user?.display_name,
      email: attributes.email ?? user?.email,
    });
    if (
      user &&
      ((displayName &&
        displayName !== user.display_name &&
        looksLikePlaceholderName(
          String(user.display_name ?? ""),
          attributes.email ?? user?.email,
        )) ||
        (lastName && !String(user.last_name ?? "").trim()))
    ) {
      await pool.query(
        `UPDATE users SET
           display_name=CASE WHEN $2 <> '' THEN $2 ELSE display_name END,
           last_name=CASE WHEN $3 <> '' THEN $3 ELSE last_name END,
           updated_at=now()
         WHERE id=$1`,
        [auth.sub, displayName, lastName],
      );
    }
    return {
      data: {
        user: {
          sub: auth.sub,
          email: attributes.email ?? user?.email ?? null,
          displayName,
          lastName,
          preferredLanguage: user?.preferred_language ?? null,
          avatarKey,
          avatarUrl,
          picture: avatarUrl,
          destinationCity: user?.destination_city ?? null,
          interestedCategories: user?.interested_categories ?? [],
          onboardingCompleted: Boolean(user?.onboarding_completed_at),
        },
        memberships: membershipRows,
      },
    };
  });

  app.delete("/me", async (request, reply) => {
    const auth = requireUser(request);
    await inTransaction(async (client) => {
      await retireUserAccount(client, auth.sub);
    });
    return reply.code(204).send();
  });

  app.patch("/me", async (request) => {
    const auth = requireUser(request);
    const body = z
      .object({
        displayName: z.string().min(1).max(100).optional(),
        lastName: z.string().min(1).max(100).optional(),
        preferredLanguage: z.enum(["ru", "zh-Hans", "en"]).optional(),
        destinationCity: z.string().min(1).max(80).optional(),
        interestedCategories: z.array(z.string().min(1).max(40)).max(20).optional(),
        onboardingCompleted: z.boolean().optional(),
      })
      .refine((v) => Object.keys(v).length > 0)
      .parse(request.body);
    const result = await pool.query(
      `UPDATE users SET
         display_name=coalesce($2,display_name),
         last_name=coalesce($3,last_name),
         preferred_language=coalesce($4,preferred_language),
         destination_city=coalesce($5,destination_city),
         interested_categories=coalesce($6,interested_categories),
         onboarding_completed_at=CASE
           WHEN $7::boolean IS TRUE THEN coalesce(onboarding_completed_at, now())
           WHEN $7::boolean IS FALSE THEN NULL
           ELSE onboarding_completed_at
         END,
         updated_at=now()
       WHERE id=$1
       RETURNING id,email,display_name,last_name,preferred_language,avatar_key,
                 destination_city,interested_categories,onboarding_completed_at`,
      [
        auth.sub,
        body.displayName ?? null,
        body.lastName ?? null,
        body.preferredLanguage ?? null,
        body.destinationCity ?? null,
        body.interestedCategories ?? null,
        body.onboardingCompleted ?? null,
      ],
    );
    const row = result.rows[0];
    return {
      data: {
        id: row?.id,
        email: row?.email,
        displayName: row?.display_name,
        lastName: row?.last_name ?? null,
        preferredLanguage: row?.preferred_language,
        destinationCity: row?.destination_city ?? null,
        interestedCategories: row?.interested_categories ?? [],
        onboardingCompleted: Boolean(row?.onboarding_completed_at),
        avatarUrl: await avatarUrlForKey(row?.avatar_key),
      },
    };
  });

  app.post("/me/avatar/presign", async (request, reply) => {
    const auth = requireUser(request);
    const body = z
      .object({
        contentType: z.string(),
        sizeBytes: z.number().int().positive().max(maxAvatarBytes),
      })
      .parse(request.body);
    if (!allowedAvatarTypes.has(body.contentType)) {
      throw new ApiError(415, "UNSUPPORTED_MEDIA_TYPE", "Unsupported image type.");
    }
    const upload = await createUpload(body.contentType, body.sizeBytes, auth.sub);
    return reply.code(201).send({
      data: {
        key: upload.key,
        uploadUrl: upload.url,
        expiresIn: upload.expiresIn,
      },
    });
  });

  app.put("/me/avatar", async (request) => {
    const auth = requireUser(request);
    const body = z
      .object({
        key: z.string().regex(PENDING_UPLOAD_KEY_PATTERN),
        contentType: z.string(),
      })
      .parse(request.body);
    assertOwnedPendingUploadKey(body.key, auth.sub);
    if (!allowedAvatarTypes.has(body.contentType)) {
      throw new ApiError(415, "UNSUPPORTED_MEDIA_TYPE", "Unsupported image type.");
    }
    const head = await verifyUpload(body.key);
    if (!head.ContentLength || head.ContentLength > maxAvatarBytes) {
      throw new ApiError(400, "INVALID_UPLOAD", "Uploaded object failed validation.");
    }
    await pool.query(
      `INSERT INTO media(owner_id,entity_type,entity_id,storage_key,mime_type,size_bytes,upload_completed_at)
       VALUES($1,'USER_AVATAR',$2,$3,$4,$5,now())`,
      [
        auth.sub,
        auth.sub,
        body.key,
        head.ContentType ?? body.contentType,
        head.ContentLength,
      ],
    );
    const result = await pool.query(
      `UPDATE users SET avatar_key=$2,updated_at=now()
       WHERE id=$1 AND deleted_at IS NULL
       RETURNING id,email,display_name,avatar_key`,
      [auth.sub, body.key],
    );
    if (!result.rows[0]) {
      throw new ApiError(404, "USER_NOT_FOUND", "User was not found.");
    }
    const avatarUrl = await createDownload(body.key);
    return {
      data: {
        avatarKey: body.key,
        avatarUrl,
        picture: avatarUrl,
      },
    };
  });

  app.delete("/me/avatar", async (request, reply) => {
    const auth = requireUser(request);
    await pool.query(
      `UPDATE users SET avatar_key=NULL,updated_at=now()
       WHERE id=$1 AND deleted_at IS NULL`,
      [auth.sub],
    );
    return reply.code(204).send();
  });

  app.get("/me/favorites", async (request) => {
    const auth = requireUser(request);
    const result = await pool.query(
      `SELECT p.id,p.name_zh,p.name_ru,p.name_en,p.address_zh,p.address_ru,
       p.latitude,p.longitude,p.rating,p.review_count,f.created_at
       FROM favorites f JOIN places p ON p.id=f.place_id
       WHERE f.user_id=$1 ORDER BY f.created_at DESC`,
      [auth.sub],
    );
    return { data: result.rows };
  });
  app.put("/me/favorites/:placeId", async (request, reply) => {
    const auth = requireUser(request);
    const { placeId } = z.object({ placeId: z.string().uuid() }).parse(request.params);
    await pool.query(
      "INSERT INTO favorites(user_id,place_id) VALUES($1,$2) ON CONFLICT DO NOTHING",
      [auth.sub, placeId],
    );
    return reply.code(204).send();
  });
  app.delete("/me/favorites/:placeId", async (request, reply) => {
    const auth = requireUser(request);
    const { placeId } = z.object({ placeId: z.string().uuid() }).parse(request.params);
    await pool.query("DELETE FROM favorites WHERE user_id=$1 AND place_id=$2", [auth.sub, placeId]);
    return reply.code(204).send();
  });
  app.get("/collections", async (request) => {
    const auth = requireUser(request);
    const result = await pool.query(
      `SELECT c.*,COALESCE(json_agg(json_build_object('placeId',cp.place_id,'sortOrder',cp.sort_order))
       FILTER(WHERE cp.place_id IS NOT NULL),'[]') places FROM collections c
       LEFT JOIN collection_places cp ON cp.collection_id=c.id
       WHERE c.user_id=$1 GROUP BY c.id ORDER BY c.updated_at DESC`,
      [auth.sub],
    );
    return { data: result.rows };
  });
  app.post("/collections", async (request, reply) => {
    const auth = requireUser(request);
    const body = z
      .object({
        name: z.string().min(1).max(100),
        description: z.string().max(500).optional(),
        privacy: z.enum(["PRIVATE", "UNLISTED", "PUBLIC"]).default("PRIVATE"),
      })
      .parse(request.body);
    const result = await pool.query(
      `INSERT INTO collections(user_id,name,description,privacy) VALUES($1,$2,$3,$4) RETURNING *`,
      [auth.sub, body.name, body.description ?? null, body.privacy],
    );
    return reply.code(201).send({ data: result.rows[0] });
  });
  app.patch("/collections/:collectionId", async (request) => {
    const auth = requireUser(request);
    const params = z.object({ collectionId: z.string().uuid() }).parse(request.params);
    const body = z
      .object({
        name: z.string().min(1).max(100).optional(),
        description: z.string().max(500).nullable().optional(),
        privacy: z.enum(["PRIVATE", "UNLISTED", "PUBLIC"]).optional(),
      })
      .parse(request.body);
    const result = await pool.query(
      `UPDATE collections SET name=coalesce($3,name),description=coalesce($4,description),
       privacy=coalesce($5,privacy),updated_at=now() WHERE id=$1 AND user_id=$2 RETURNING *`,
      [
        params.collectionId,
        auth.sub,
        body.name ?? null,
        body.description ?? null,
        body.privacy ?? null,
      ],
    );
    if (!result.rows[0]) throw new ApiError(404, "COLLECTION_NOT_FOUND", "Collection was not found.");
    return { data: result.rows[0] };
  });
  app.delete("/collections/:collectionId", async (request, reply) => {
    const auth = requireUser(request);
    const { collectionId } = z.object({ collectionId: z.string().uuid() }).parse(request.params);
    const result = await pool.query("DELETE FROM collections WHERE id=$1 AND user_id=$2", [
      collectionId,
      auth.sub,
    ]);
    if (!result.rowCount) throw new ApiError(404, "COLLECTION_NOT_FOUND", "Collection was not found.");
    return reply.code(204).send();
  });
}
