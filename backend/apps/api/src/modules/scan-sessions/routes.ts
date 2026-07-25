import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { pool } from "../../database/pool.js";
import { ApiError } from "../../lib/errors.js";
import { requireUser } from "../../plugins/auth.js";
import { requireBusinessAccess } from "../commerce/support.js";

const uuid = z.string().uuid();
const SESSION_TTL_MS = 20 * 60 * 1000;

function sessionToken() {
  return `scan_${crypto.randomUUID().replaceAll("-", "")}`;
}

export async function scanSessionRoutes(app: FastifyInstance) {
  app.post("/business/scan-sessions", async (request, reply) => {
    const auth = requireUser(request);
    const body = z.object({ businessId: uuid }).parse(request.body);
    await requireBusinessAccess(pool, request, body.businessId);
    const token = sessionToken();
    const expiresAt = new Date(Date.now() + SESSION_TTL_MS);
    const row = (await pool.query(
      `INSERT INTO scan_sessions(business_id,created_by,token,expires_at)
       VALUES($1,$2,$3,$4)
       RETURNING id,business_id,token,status,last_payload,last_scanned_at,expires_at,created_at`,
      [body.businessId, auth.sub, token, expiresAt]
    )).rows[0];
    return reply.code(201).send({ data: row });
  });

  app.get("/business/scan-sessions/:sessionId", async (request) => {
    const { sessionId } = z.object({ sessionId: uuid }).parse(request.params);
    const query = z.object({ businessId: uuid }).parse(request.query);
    await requireBusinessAccess(pool, request, query.businessId);
    const row = (await pool.query(
      `SELECT id,business_id,token,status,last_payload,last_scanned_at,expires_at,created_at
         FROM scan_sessions WHERE id=$1 AND business_id=$2`,
      [sessionId, query.businessId]
    )).rows[0];
    if (!row) throw new ApiError(404, "SCAN_SESSION_NOT_FOUND", "Scan session was not found.");
    return { data: row };
  });

  app.post("/business/scan-sessions/:sessionId/close", async (request) => {
    const { sessionId } = z.object({ sessionId: uuid }).parse(request.params);
    const body = z.object({ businessId: uuid }).parse(request.body ?? {});
    await requireBusinessAccess(pool, request, body.businessId);
    const row = (await pool.query(
      `UPDATE scan_sessions SET status='CLOSED',updated_at=now()
        WHERE id=$1 AND business_id=$2
      RETURNING id,status`,
      [sessionId, body.businessId]
    )).rows[0];
    if (!row) throw new ApiError(404, "SCAN_SESSION_NOT_FOUND", "Scan session was not found.");
    return { data: row };
  });

  // Phone companion page posts here with the session token (no Cognito required).
  app.post("/scan-sessions/:token/payload", async (request, reply) => {
    const { token } = z.object({ token: z.string().min(16).max(80) }).parse(request.params);
    const body = z.object({ payload: z.string().min(1).max(500) }).parse(request.body);
    const updated = (await pool.query(
      `UPDATE scan_sessions
          SET last_payload=$2, last_scanned_at=now(), updated_at=now()
        WHERE token=$1 AND status='OPEN' AND expires_at > now()
      RETURNING id,last_payload,last_scanned_at,expires_at,status`,
      [token, body.payload.trim()]
    )).rows[0];
    if (!updated) {
      const exists = (await pool.query(`SELECT status,expires_at FROM scan_sessions WHERE token=$1`, [token])).rows[0];
      if (!exists) throw new ApiError(404, "SCAN_SESSION_NOT_FOUND", "Scan session was not found.");
      throw new ApiError(410, "SCAN_SESSION_EXPIRED", "Scan session expired. Create a new phone link.");
    }
    return reply.code(201).send({ data: updated });
  });

  app.get("/scan-sessions/:token", async (request) => {
    const { token } = z.object({ token: z.string().min(16).max(80) }).parse(request.params);
    const row = (await pool.query(
      `SELECT id,status,expires_at,last_scanned_at
         FROM scan_sessions WHERE token=$1`,
      [token]
    )).rows[0];
    if (!row) throw new ApiError(404, "SCAN_SESSION_NOT_FOUND", "Scan session was not found.");
    const expired = row.status !== "OPEN" || new Date(row.expires_at) <= new Date();
    return {
      data: {
        id: row.id,
        status: expired ? "CLOSED" : row.status,
        expires_at: row.expires_at,
        last_scanned_at: row.last_scanned_at,
      },
    };
  });
}
