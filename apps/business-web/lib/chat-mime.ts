const ALLOWED = new Set([
  "image/jpeg",
  "image/png",
  "image/webp",
  "image/gif",
  "video/mp4",
  "video/quicktime",
  "video/webm",
  "audio/mp4",
  "audio/m4a",
  "audio/mpeg",
  "audio/aac",
  "audio/x-m4a",
  "audio/webm",
  "audio/ogg",
  "application/pdf",
]);

const EXT_MAP: Record<string, string> = {
  jpg: "image/jpeg",
  jpeg: "image/jpeg",
  png: "image/png",
  webp: "image/webp",
  gif: "image/gif",
  mp4: "video/mp4",
  mov: "video/quicktime",
  webm: "video/webm",
  m4a: "audio/mp4",
  mp3: "audio/mpeg",
  aac: "audio/aac",
  ogg: "audio/ogg",
  pdf: "application/pdf",
};

const ALIAS: Record<string, string> = {
  "image/jpg": "image/jpeg",
  "audio/x-mp4": "audio/mp4",
  "audio/mp4a-latm": "audio/mp4",
};

export function normalizeChatMime(file: File): string {
  const raw = (file.type || "").toLowerCase().trim();
  const aliased = ALIAS[raw] ?? raw;
  if (ALLOWED.has(aliased)) return aliased;
  const ext = file.name.split(".").pop()?.toLowerCase() ?? "";
  const fromExt = EXT_MAP[ext];
  if (fromExt && ALLOWED.has(fromExt)) return fromExt;
  throw new Error(
    `Формат файла не поддерживается (${file.type || ext || "unknown"}). Используйте JPEG, PNG, WebP, GIF, MP4, WebM, M4A/WebM audio или PDF.`,
  );
}

export function messageTypeFromMime(mime: string): "IMAGE" | "VIDEO" | "VOICE" | "FILE" {
  if (mime.startsWith("image/")) return "IMAGE";
  if (mime.startsWith("video/")) return "VIDEO";
  if (mime.startsWith("audio/")) return "VOICE";
  return "FILE";
}
