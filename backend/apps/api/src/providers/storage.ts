import { randomUUID } from "node:crypto";
import { GetObjectCommand, HeadObjectCommand, PutObjectCommand, S3Client } from "@aws-sdk/client-s3";
import { getSignedUrl } from "@aws-sdk/s3-request-presigner";
import { config } from "../config.js";
import { ApiError } from "../lib/errors.js";

const client = new S3Client({
  region: config.S3_REGION,
  endpoint: config.S3_ENDPOINT,
  forcePathStyle: config.S3_FORCE_PATH_STYLE,
  credentials: config.S3_ACCESS_KEY_ID && config.S3_SECRET_ACCESS_KEY
    ? { accessKeyId: config.S3_ACCESS_KEY_ID, secretAccessKey: config.S3_SECRET_ACCESS_KEY }
    : undefined
});

/** pending/{ownerUuid}/{yyyy-mm-dd}/{objectUuid} — owner is always the authenticated actor. */
export const PENDING_UPLOAD_KEY_PATTERN =
  /^pending\/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\/[0-9-]+\/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function buildPendingUploadKey(ownerId: string): string {
  return `pending/${ownerId}/${new Date().toISOString().slice(0, 10)}/${randomUUID()}`;
}

export function assertOwnedPendingUploadKey(key: string, ownerId: string): void {
  if (
    !PENDING_UPLOAD_KEY_PATTERN.test(key) ||
    !key.toLowerCase().startsWith(`pending/${ownerId.toLowerCase()}/`)
  ) {
    throw new ApiError(400, "INVALID_UPLOAD_KEY", "Upload key is invalid.");
  }
}

export async function createUpload(contentType: string, size: number, ownerId: string) {
  const key = buildPendingUploadKey(ownerId);
  const command = new PutObjectCommand({
    Bucket: config.S3_BUCKET, Key: key, ContentType: contentType,
    Metadata: { "expected-size": String(size), "owner-id": ownerId }
  });
  return { key, url: await getSignedUrl(client, command, { expiresIn: 300 }), expiresIn: 300 };
}

export async function verifyUpload(key: string) {
  return client.send(new HeadObjectCommand({ Bucket: config.S3_BUCKET, Key: key }));
}

export async function createDownload(key: string) {
  return getSignedUrl(
    client,
    new GetObjectCommand({ Bucket: config.S3_BUCKET, Key: key }),
    { expiresIn: 300 },
  );
}

export async function getObjectBytes(key: string) {
  const response = await client.send(
    new GetObjectCommand({ Bucket: config.S3_BUCKET, Key: key }),
  );
  if (!response.Body) throw new Error(`S3 object has no body: ${key}`);
  const bytes = await response.Body.transformToByteArray();
  return {
    bytes: Buffer.from(bytes),
    contentType: response.ContentType ?? "application/octet-stream",
  };
}
