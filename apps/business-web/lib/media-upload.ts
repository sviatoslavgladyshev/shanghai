import { apiFetch } from "@/lib/api";

const ALLOWED_IMAGE_TYPES = new Set([
  "image/jpeg",
  "image/png",
  "image/webp",
]);

export const MAX_PROFILE_IMAGE_BYTES = 5 * 1024 * 1024;

export function assertProfileImageFile(file: File) {
  const contentType = file.type || "application/octet-stream";
  if (!ALLOWED_IMAGE_TYPES.has(contentType)) {
    throw new Error("Допустимы JPEG, PNG или WebP.");
  }
  if (file.size <= 0 || file.size > MAX_PROFILE_IMAGE_BYTES) {
    throw new Error("Размер файла — до 5 МБ.");
  }
  return contentType;
}

/**
 * Presign → PUT to S3 → confirm with the API.
 * `presignPath` and `confirmPath` are absolute API paths under /api/v1.
 */
export async function uploadViaPresign(options: {
  file: File;
  presignPath: string;
  confirmPath: string;
  confirmMethod?: "PUT" | "POST";
}): Promise<{ key: string; url?: string }> {
  const contentType = assertProfileImageFile(options.file);
  const presign = await apiFetch<{
    key: string;
    uploadUrl: string;
  }>(options.presignPath, {
    method: "POST",
    body: JSON.stringify({
      contentType,
      sizeBytes: options.file.size,
    }),
  });

  const put = await fetch(presign.uploadUrl, {
    method: "PUT",
    headers: { "content-type": contentType },
    body: options.file,
  });
  if (!put.ok) {
    throw new Error("Не удалось загрузить файл в хранилище.");
  }

  const confirmed = await apiFetch<{
    key?: string;
    avatarUrl?: string;
    logoUrl?: string;
    picture?: string;
  }>(options.confirmPath, {
    method: options.confirmMethod ?? "PUT",
    body: JSON.stringify({
      key: presign.key,
      contentType,
    }),
  });

  return {
    key: confirmed.key ?? presign.key,
    url: confirmed.avatarUrl ?? confirmed.logoUrl ?? confirmed.picture,
  };
}
