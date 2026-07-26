import { createCipheriv, createDecipheriv, createHash, randomBytes } from "node:crypto";
import { config } from "../config.js";

export const MESSAGE_ENC_PREFIX = "enc:v1:";

function masterKeyBytes(): Buffer {
  const raw =
    config.MESSAGE_ENCRYPTION_KEY?.trim() ||
    config.SOCIAL_AUTH_PEPPER?.trim() ||
    "ateno-dev-message-encryption-key";
  return createHash("sha256").update(raw).digest();
}

/** AES-256-GCM encrypt. Returns prefixed ciphertext safe to store in messages.body. */
export function encryptMessageBody(plaintext: string): string {
  if (!plaintext) return plaintext;
  if (plaintext.startsWith(MESSAGE_ENC_PREFIX)) return plaintext;
  const iv = randomBytes(12);
  const cipher = createCipheriv("aes-256-gcm", masterKeyBytes(), iv);
  const encrypted = Buffer.concat([cipher.update(plaintext, "utf8"), cipher.final()]);
  const tag = cipher.getAuthTag();
  return `${MESSAGE_ENC_PREFIX}${Buffer.concat([iv, tag, encrypted]).toString("base64url")}`;
}

/** Decrypt stored body. Plain legacy rows pass through unchanged. */
export function decryptMessageBody(stored: string | null | undefined): string {
  if (!stored) return "";
  if (!stored.startsWith(MESSAGE_ENC_PREFIX)) return stored;
  try {
    const raw = Buffer.from(stored.slice(MESSAGE_ENC_PREFIX.length), "base64url");
    const iv = raw.subarray(0, 12);
    const tag = raw.subarray(12, 28);
    const data = raw.subarray(28);
    const decipher = createDecipheriv("aes-256-gcm", masterKeyBytes(), iv);
    decipher.setAuthTag(tag);
    return Buffer.concat([decipher.update(data), decipher.final()]).toString("utf8");
  } catch {
    return "[не удалось расшифровать]";
  }
}

export function isEncryptedBody(stored: string | null | undefined): boolean {
  return Boolean(stored?.startsWith(MESSAGE_ENC_PREFIX));
}

/** Safe notification/list preview that never leaks ciphertext. */
export function messagePreview(storedOrPlain: string | null | undefined, max = 120): string {
  if (!storedOrPlain) return "Вложение";
  const plain = decryptMessageBody(storedOrPlain);
  if (!plain.trim()) return "Вложение";
  try {
    const parsed = JSON.parse(plain) as { label?: string; lat?: number };
    if (typeof parsed.lat === "number") return parsed.label || "Геолокация";
  } catch {
    // plain text
  }
  return plain.slice(0, max);
}
