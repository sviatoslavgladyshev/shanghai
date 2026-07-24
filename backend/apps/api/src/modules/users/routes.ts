import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { pool } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";
import { CognitoIdentityProviderClient, GetUserCommand } from "@aws-sdk/client-cognito-identity-provider";
import { config } from "../../config.js";

const cognito = new CognitoIdentityProviderClient({region:config.S3_REGION});

export async function userRoutes(app: FastifyInstance): Promise<void> {
  app.get("/me", async (request) => {
    const auth = requireUser(request);
    const accessToken=request.headers.authorization?.slice(7);
    const cognitoProfile=accessToken
      ? await cognito.send(new GetUserCommand({AccessToken:accessToken}))
      : undefined;
    const attributes=Object.fromEntries((cognitoProfile?.UserAttributes??[])
      .map(attribute=>[attribute.Name,attribute.Value]));
    if(attributes.email){
      await pool.query(`UPDATE users SET email=$2,display_name=coalesce(nullif($3,''),display_name),
        email_verified_at=CASE WHEN $4='true' THEN coalesce(email_verified_at,now()) ELSE email_verified_at END,
        updated_at=now() WHERE id=$1`,
        [auth.sub,attributes.email,attributes.name??"",attributes.email_verified]);
    }
    const result = await pool.query(
      `SELECT id,email,display_name FROM users WHERE id=$1 AND deleted_at IS NULL`,
      [auth.sub]
    );
    const memberships = await pool.query(
      `SELECT b.id AS "businessId",b.public_name AS "businessName",
              bm.business_role AS role,bm.status
         FROM business_memberships bm JOIN businesses b ON b.id=bm.business_id
        WHERE bm.user_id=$1 AND bm.status='active' AND b.status='ACTIVE'
        ORDER BY b.public_name,b.id`,
      [auth.sub]
    );
    const user = result.rows[0];
    return { data: {
      user: {
        sub: auth.sub,
        email: attributes.email ?? user?.email ?? null,
        displayName: attributes.name ?? user?.display_name ?? auth.username
      },
      memberships: memberships.rows
    } };
  });
  app.patch("/me", async (request) => {
    const auth = requireUser(request);
    const body = z.object({
      displayName: z.string().min(1).max(100).optional(),
      preferredLanguage: z.enum(["ru", "zh-Hans", "en"]).optional()
    }).refine((v) => Object.keys(v).length > 0).parse(request.body);
    const result = await pool.query(
      `UPDATE users SET display_name=coalesce($2,display_name),
       preferred_language=coalesce($3,preferred_language),updated_at=now()
       WHERE id=$1 RETURNING id,email,display_name,preferred_language`,
      [auth.sub, body.displayName ?? null, body.preferredLanguage ?? null]
    );
    return { data: result.rows[0] };
  });
  app.get("/me/favorites", async (request) => {
    const auth = requireUser(request);
    const result = await pool.query(
      `SELECT p.id,p.name_zh,p.name_ru,p.name_en,p.address_zh,p.address_ru,
       p.latitude,p.longitude,p.rating,p.review_count,f.created_at
       FROM favorites f JOIN places p ON p.id=f.place_id
       WHERE f.user_id=$1 ORDER BY f.created_at DESC`,
      [auth.sub]
    );
    return { data: result.rows };
  });
  app.put("/me/favorites/:placeId", async (request, reply) => {
    const auth = requireUser(request);
    const { placeId } = z.object({ placeId: z.string().uuid() }).parse(request.params);
    await pool.query(
      "INSERT INTO favorites(user_id,place_id) VALUES($1,$2) ON CONFLICT DO NOTHING",
      [auth.sub, placeId]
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
      [auth.sub]
    );
    return { data: result.rows };
  });
  app.post("/collections", async (request, reply) => {
    const auth = requireUser(request);
    const body = z.object({
      name: z.string().min(1).max(100),
      description: z.string().max(500).optional(),
      privacy: z.enum(["PRIVATE", "UNLISTED", "PUBLIC"]).default("PRIVATE")
    }).parse(request.body);
    const result = await pool.query(
      `INSERT INTO collections(user_id,name,description,privacy) VALUES($1,$2,$3,$4) RETURNING *`,
      [auth.sub, body.name, body.description ?? null, body.privacy]
    );
    return reply.code(201).send({ data: result.rows[0] });
  });
  app.patch("/collections/:collectionId", async (request) => {
    const auth = requireUser(request);
    const params = z.object({ collectionId: z.string().uuid() }).parse(request.params);
    const body = z.object({
      name: z.string().min(1).max(100).optional(),
      description: z.string().max(500).nullable().optional(),
      privacy: z.enum(["PRIVATE", "UNLISTED", "PUBLIC"]).optional()
    }).parse(request.body);
    const result = await pool.query(
      `UPDATE collections SET name=coalesce($3,name),description=coalesce($4,description),
       privacy=coalesce($5,privacy),updated_at=now() WHERE id=$1 AND user_id=$2 RETURNING *`,
      [params.collectionId, auth.sub, body.name ?? null, body.description ?? null, body.privacy ?? null]
    );
    if (!result.rows[0]) throw new ApiError(404, "COLLECTION_NOT_FOUND", "Collection was not found.");
    return { data: result.rows[0] };
  });
  app.delete("/collections/:collectionId", async (request, reply) => {
    const auth = requireUser(request);
    const { collectionId } = z.object({ collectionId: z.string().uuid() }).parse(request.params);
    const result = await pool.query("DELETE FROM collections WHERE id=$1 AND user_id=$2", [collectionId, auth.sub]);
    if (!result.rowCount) throw new ApiError(404, "COLLECTION_NOT_FOUND", "Collection was not found.");
    return reply.code(204).send();
  });
}
