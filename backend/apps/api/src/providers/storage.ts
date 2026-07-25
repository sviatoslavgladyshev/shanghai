import { randomUUID } from "node:crypto";
import { GetObjectCommand, HeadObjectCommand, PutObjectCommand, S3Client } from "@aws-sdk/client-s3";
import { getSignedUrl } from "@aws-sdk/s3-request-presigner";
import { config } from "../config.js";

const client = new S3Client({
  region: config.S3_REGION,
  endpoint: config.S3_ENDPOINT,
  forcePathStyle: config.S3_FORCE_PATH_STYLE,
  credentials: config.S3_ACCESS_KEY_ID && config.S3_SECRET_ACCESS_KEY
    ? { accessKeyId: config.S3_ACCESS_KEY_ID, secretAccessKey: config.S3_SECRET_ACCESS_KEY }
    : undefined
});

export async function createUpload(contentType: string, size: number) {
  const key = `pending/${new Date().toISOString().slice(0, 10)}/${randomUUID()}`;
  const command = new PutObjectCommand({
    Bucket: config.S3_BUCKET, Key: key, ContentType: contentType,
    Metadata: { "expected-size": String(size) }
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
