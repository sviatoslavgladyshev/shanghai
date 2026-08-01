import { apiFetch } from "@/lib/api";

const ALLOWED_IMAGE_TYPES = new Set([
  "image/jpeg",
  "image/png",
  "image/webp",
]);

export const MAX_PROFILE_IMAGE_BYTES = 5 * 1024 * 1024;

/** Recommended business logo: square mark shown on cards and detail. */
export const LOGO_IMAGE_SPEC = {
  recommendedWidth: 512,
  recommendedHeight: 512,
  minSide: 256,
  maxSide: 2048,
  /** Accept near-square (width/height). */
  minAspect: 0.9,
  maxAspect: 1.1,
} as const;

/** Recommended business banner: wide cover on the detail hero. */
export const BANNER_IMAGE_SPEC = {
  recommendedWidth: 1600,
  recommendedHeight: 900,
  minWidth: 800,
  minHeight: 400,
  maxWidth: 4096,
  maxHeight: 4096,
  /** Accept ~16:9 landscape. */
  minAspect: 1.5,
  maxAspect: 2.0,
} as const;

export type ImageDimensionSpec = {
  recommendedWidth: number;
  recommendedHeight: number;
  minAspect: number;
  maxAspect: number;
  minSide?: number;
  maxSide?: number;
  minWidth?: number;
  minHeight?: number;
  maxWidth?: number;
  maxHeight?: number;
};

export function assertProfileImageFile(file: File) {
  const contentType = file.type || "application/octet-stream";
  if (!ALLOWED_IMAGE_TYPES.has(contentType)) {
    throw new Error("IMAGE_TYPE");
  }
  if (file.size <= 0 || file.size > MAX_PROFILE_IMAGE_BYTES) {
    throw new Error("IMAGE_SIZE");
  }
  return contentType;
}

function readImageSize(file: File): Promise<{ width: number; height: number }> {
  return new Promise((resolve, reject) => {
    const url = URL.createObjectURL(file);
    const image = new Image();
    image.onload = () => {
      URL.revokeObjectURL(url);
      resolve({ width: image.naturalWidth, height: image.naturalHeight });
    };
    image.onerror = () => {
      URL.revokeObjectURL(url);
      reject(new Error("IMAGE_UNREADABLE"));
    };
    image.src = url;
  });
}

export async function assertImageDimensions(
  file: File,
  spec: ImageDimensionSpec,
) {
  const { width, height } = await readImageSize(file);
  if (!width || !height) throw new Error("IMAGE_UNREADABLE");
  const aspect = width / height;
  if (aspect < spec.minAspect || aspect > spec.maxAspect) {
    throw new Error("IMAGE_ASPECT");
  }
  if (spec.minSide != null && Math.min(width, height) < spec.minSide) {
    throw new Error("IMAGE_TOO_SMALL");
  }
  if (spec.maxSide != null && Math.max(width, height) > spec.maxSide) {
    throw new Error("IMAGE_TOO_LARGE");
  }
  if (spec.minWidth != null && width < spec.minWidth) {
    throw new Error("IMAGE_TOO_SMALL");
  }
  if (spec.minHeight != null && height < spec.minHeight) {
    throw new Error("IMAGE_TOO_SMALL");
  }
  if (spec.maxWidth != null && width > spec.maxWidth) {
    throw new Error("IMAGE_TOO_LARGE");
  }
  if (spec.maxHeight != null && height > spec.maxHeight) {
    throw new Error("IMAGE_TOO_LARGE");
  }
  return { width, height };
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
  dimensionSpec?: ImageDimensionSpec;
}): Promise<{ key: string; url?: string }> {
  const contentType = assertProfileImageFile(options.file);
  if (options.dimensionSpec) {
    await assertImageDimensions(options.file, options.dimensionSpec);
  }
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
    throw new Error("IMAGE_STORAGE");
  }

  const confirmed = await apiFetch<{
    key?: string;
    avatarUrl?: string;
    logoUrl?: string;
    bannerUrl?: string;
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
    url:
      confirmed.avatarUrl ??
      confirmed.logoUrl ??
      confirmed.bannerUrl ??
      confirmed.picture,
  };
}

export function mediaUploadErrorMessage(
  error: unknown,
  t: (key: string, vars?: Record<string, string | number>) => string,
): string {
  const code = error instanceof Error ? error.message : "";
  switch (code) {
    case "IMAGE_TYPE":
      return t("media.errors.type");
    case "IMAGE_SIZE":
      return t("media.errors.size");
    case "IMAGE_ASPECT":
      return t("media.errors.aspect");
    case "IMAGE_TOO_SMALL":
      return t("media.errors.tooSmall");
    case "IMAGE_TOO_LARGE":
      return t("media.errors.tooLarge");
    case "IMAGE_UNREADABLE":
      return t("media.errors.unreadable");
    case "IMAGE_STORAGE":
      return t("media.errors.storage");
    default:
      return error instanceof Error && error.message && !error.message.startsWith("IMAGE_")
        ? error.message
        : t("media.errors.generic");
  }
}
