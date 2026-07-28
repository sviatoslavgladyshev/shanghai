import { existsSync, readFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { createHash as cryptoHash, randomUUID } from "node:crypto";
import { deflateSync } from "node:zlib";
import JSZip from "jszip";
import forge from "node-forge";
import { SignJWT, importPKCS8 } from "jose";
import { config } from "../config.js";
import { resolvePem } from "./pem.js";

export type WalletPassInput = {
  kind: "booking" | "coupon";
  id: string;
  serialNumber: string;
  title: string;
  /** Human-readable secondary line (e.g. formatted date/time). */
  subtitle: string;
  detail?: string;
  qrPayload: string;
  relevantDate?: string | null;
  expirationDate?: string | null;
  /** Optional split fields for richer booking layout. */
  dateLabel?: string;
  timeLabel?: string;
  guestsLabel?: string;
  locationLabel?: string;
};

/** Formats an ISO timestamp for Wallet field display (never raw ISO). */
export function formatWalletDateTime(
  iso: string | Date,
  locale: string = "ru-RU"
): { date: string; time: string; combined: string } {
  const value = iso instanceof Date ? iso : new Date(iso);
  if (Number.isNaN(value.getTime())) {
    const raw = String(iso);
    return { date: raw, time: "", combined: raw };
  }
  const date = new Intl.DateTimeFormat(locale, {
    weekday: "short",
    day: "numeric",
    month: "short",
    year: "numeric",
  }).format(value);
  const time = new Intl.DateTimeFormat(locale, {
    hour: "2-digit",
    minute: "2-digit",
    hour12: false,
  }).format(value);
  return { date, time, combined: `${date} · ${time}` };
}

export function appleWalletReady(): boolean {
  return Boolean(
    config.applePassTypeIdentifier &&
      config.appleTeamIdentifier &&
      config.applePassCertPem &&
      config.applePassKeyPem &&
      config.appleWwdrCertPem
  );
}

export function googleWalletReady(): boolean {
  // Google Wallet stays disabled until issuer credentials are provided later.
  return false;
}

function pngChunk(type: string, data: Buffer): Buffer {
  const typeBuf = Buffer.from(type);
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length, 0);
  const crcBuf = Buffer.alloc(4);
  let c = ~0;
  const bytes = Buffer.concat([typeBuf, data]);
  for (let i = 0; i < bytes.length; i++) {
    c ^= bytes[i]!;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
  }
  crcBuf.writeUInt32BE((~c) >>> 0, 0);
  return Buffer.concat([len, typeBuf, data, crcBuf]);
}

/** Solid-color PNG at exact Apple Wallet pixel dimensions (fallback only). */
function solidPng(width: number, height: number, r: number, g: number, b: number): Buffer {
  const signature = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0);
  ihdr.writeUInt32BE(height, 4);
  ihdr[8] = 8;
  ihdr[9] = 2;
  const stride = 1 + width * 3;
  const raw = Buffer.alloc(stride * height);
  for (let y = 0; y < height; y++) {
    const row = y * stride;
    raw[row] = 0;
    for (let x = 0; x < width; x++) {
      const i = row + 1 + x * 3;
      raw[i] = r;
      raw[i + 1] = g;
      raw[i + 2] = b;
    }
  }
  return Buffer.concat([
    signature,
    pngChunk("IHDR", ihdr),
    pngChunk("IDAT", deflateSync(raw)),
    pngChunk("IEND", Buffer.alloc(0)),
  ]);
}

function walletAssetDir(): string {
  const here = dirname(fileURLToPath(import.meta.url));
  const candidates = [
    resolve(here, "../../../assets/wallet"), // apps/api/src/lib → apps/api/assets/wallet
    resolve(here, "../../assets/wallet"), // dist/lib → assets/wallet (Docker)
    resolve(process.cwd(), "assets/wallet"),
    resolve(process.cwd(), "apps/api/assets/wallet"),
  ];
  for (const candidate of candidates) {
    if (existsSync(candidate)) return candidate;
  }
  return candidates[0]!;
}

function loadWalletAsset(name: string, fallback: Buffer): Buffer {
  const dir = walletAssetDir();
  const candidates = [resolve(dir, name)];
  // Apple-style aliases used by some asset packs.
  if (name === "logo@2x.png") candidates.push(resolve(dir, "paula.r@example.org"));
  if (name === "icon@3x.png") candidates.push(resolve(dir, "carlos.r@example.net"));
  for (const path of candidates) {
    if (existsSync(path)) return readFileSync(path);
  }
  return fallback;
}

function buildPassJson(input: WalletPassInput) {
  const common = {
    formatVersion: 1,
    passTypeIdentifier: config.applePassTypeIdentifier!,
    serialNumber: input.serialNumber,
    teamIdentifier: config.appleTeamIdentifier!,
    organizationName: config.APPLE_PASS_ORGANIZATION || "Ateno Inc.",
    description: input.title,
    // Logo image carries the wordmark; keep logoText empty to avoid "Ateno Ateno".
    logoText: "",
    foregroundColor: "rgb(255, 255, 255)",
    backgroundColor: "rgb(14, 118, 110)",
    labelColor: "rgb(204, 251, 241)",
    barcodes: [
      {
        message: input.qrPayload,
        format: "PKBarcodeFormatQR",
        messageEncoding: "iso-8859-1",
        altText: input.serialNumber.slice(0, 24),
      },
    ],
    ...(input.relevantDate ? { relevantDate: input.relevantDate } : {}),
    ...(input.expirationDate ? { expirationDate: input.expirationDate } : {}),
  };

  if (input.kind === "booking") {
    const secondary = [
      ...(input.dateLabel
        ? [{ key: "date", label: "Дата", value: input.dateLabel }]
        : [{ key: "when", label: "Когда", value: input.subtitle }]),
      ...(input.timeLabel
        ? [{ key: "time", label: "Время", value: input.timeLabel }]
        : []),
    ];
    const auxiliary = [
      ...(input.guestsLabel
        ? [{ key: "guests", label: "Гости", value: input.guestsLabel }]
        : []),
      ...(input.locationLabel
        ? [{ key: "location", label: "Локация", value: input.locationLabel }]
        : []),
    ];
    if (auxiliary.length === 0 && input.detail) {
      auxiliary.push({ key: "detail", label: "Детали", value: input.detail });
    }
    return {
      ...common,
      eventTicket: {
        headerFields: [
          { key: "code", label: "Код", value: input.serialNumber.slice(0, 16) },
        ],
        primaryFields: [
          { key: "title", label: "Место", value: input.title },
        ],
        secondaryFields: secondary,
        auxiliaryFields: auxiliary,
      },
    };
  }
  return {
    ...common,
    coupon: {
      primaryFields: [{ key: "title", label: "Купон", value: input.title }],
      secondaryFields: [{ key: "until", label: "Действует", value: input.subtitle }],
      auxiliaryFields: input.detail
        ? [{ key: "detail", label: "Условия", value: input.detail }]
        : [],
    },
  };
}

function signManifest(manifestJson: string): Buffer {
  const passCert = config.applePassCertPem!;
  const passKey = config.applePassKeyPem!;
  const wwdr = config.appleWwdrCertPem!;
  const p7 = forge.pkcs7.createSignedData();
  p7.content = forge.util.createBuffer(manifestJson, "utf8");
  const cert = forge.pki.certificateFromPem(passCert);
  const key = forge.pki.privateKeyFromPem(passKey);
  const wwdrCert = forge.pki.certificateFromPem(wwdr);
  p7.addCertificate(cert);
  p7.addCertificate(wwdrCert);
  p7.addSigner({
    key,
    certificate: cert,
    digestAlgorithm: forge.pki.oids.sha256!,
    authenticatedAttributes: [
      { type: forge.pki.oids.contentType!, value: forge.pki.oids.data },
      { type: forge.pki.oids.messageDigest! },
      { type: forge.pki.oids.signingTime!, value: new Date().toISOString() },
    ],
  });
  p7.sign({ detached: true });
  return Buffer.from(forge.asn1.toDer(p7.toAsn1()).getBytes(), "binary");
}

export async function buildApplePkpass(input: WalletPassInput): Promise<Buffer> {
  if (!appleWalletReady()) {
    throw new Error("Apple Wallet signing certificates are not configured.");
  }
  const passJson = JSON.stringify(buildPassJson(input));
  const files: Record<string, Buffer> = {
    "pass.json": Buffer.from(passJson, "utf8"),
    "icon.png": loadWalletAsset("icon.png", solidPng(29, 29, 14, 118, 110)),
    "icon@2x.png": loadWalletAsset("icon@2x.png", solidPng(58, 58, 14, 118, 110)),
    "icon@3x.png": loadWalletAsset("icon@3x.png", solidPng(87, 87, 14, 118, 110)),
    "logo.png": loadWalletAsset("logo.png", solidPng(160, 50, 45, 212, 191)),
    "logo@2x.png": loadWalletAsset("logo@2x.png", solidPng(320, 100, 45, 212, 191)),
    "logo@3x.png": loadWalletAsset("logo@3x.png", solidPng(480, 150, 45, 212, 191)),
  };
  const manifest: Record<string, string> = {};
  for (const [name, bytes] of Object.entries(files)) {
    manifest[name] = cryptoHash("sha1").update(bytes).digest("hex");
  }
  const manifestJson = JSON.stringify(manifest);
  files["manifest.json"] = Buffer.from(manifestJson, "utf8");
  files["signature"] = signManifest(manifestJson);
  const zip = new JSZip();
  for (const [name, bytes] of Object.entries(files)) zip.file(name, bytes);
  return zip.generateAsync({ type: "nodebuffer", compression: "DEFLATE" });
}

export async function buildGoogleWalletSaveUrl(input: WalletPassInput): Promise<string> {
  if (!googleWalletReady()) {
    throw new Error("Google Wallet credentials are not configured.");
  }
  const issuerId = config.GOOGLE_WALLET_ISSUER_ID!;
  const saEmail = config.GOOGLE_WALLET_SA_EMAIL!;
  const privateKey = resolvePem(
    config.GOOGLE_WALLET_SA_PRIVATE_KEY,
    config.GOOGLE_WALLET_SA_PRIVATE_KEY_PATH
  )!;
  const classId = `${issuerId}.ateno_${input.kind}`;
  const objectId = `${issuerId}.${input.kind}_${input.id.replace(/-/g, "")}_${randomUUID().slice(0, 8)}`;

  const key = await importPKCS8(privateKey, "RS256");
  const token = await new SignJWT({
    iss: saEmail,
    aud: "google",
    typ: "savetowallet",
    origins: [],
    payload: {
      genericClasses: [
        {
          id: classId,
          issuerName: config.APPLE_PASS_ORGANIZATION || "Ateno Inc.",
          reviewStatus: "UNDER_REVIEW",
          hexBackgroundColor: "#0e766e",
        },
      ],
      genericObjects: [
        {
          id: objectId,
          classId,
          state: "ACTIVE",
          hexBackgroundColor: "#0e766e",
          cardTitle: {
            defaultValue: {
              language: "ru",
              value: input.kind === "booking" ? "Бронирование Ateno" : "Купон Ateno",
            },
          },
          header: { defaultValue: { language: "ru", value: input.title } },
          subheader: { defaultValue: { language: "ru", value: input.subtitle } },
          barcode: {
            type: "QR_CODE",
            value: input.qrPayload,
            alternateText: input.serialNumber.slice(0, 24),
          },
        },
      ],
    },
  })
    .setProtectedHeader({ alg: "RS256", typ: "JWT" })
    .setIssuedAt()
    .setExpirationTime("1h")
    .sign(key);

  return `https://pay.google.com/gp/v/save/${token}`;
}

export function walletStatus() {
  return {
    appleConfigured: appleWalletReady(),
    // Explicitly report Google as unavailable until credentials are provided.
    googleConfigured: false,
  };
}
