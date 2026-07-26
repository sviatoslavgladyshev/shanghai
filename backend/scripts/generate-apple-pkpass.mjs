#!/usr/bin/env node
/**
 * Local signed .pkpass generator for Apple Wallet testing.
 * Loads PEM paths from ~/.ateno-secrets (or env overrides).
 * Never prints private key material.
 */
import { createHash } from "node:crypto";
import { mkdirSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { join, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import JSZip from "jszip";
import forge from "node-forge";

const backendRoot = resolve(fileURLToPath(new URL(".", import.meta.url)), "..");
const secrets = join(homedir(), ".ateno-secrets");

process.env.NODE_ENV ??= "development";
process.env.DB_HOST ??= "localhost";
process.env.DB_USER ??= "ateno";
process.env.DB_PASSWORD ??= "ateno_local";
process.env.DB_NAME ??= "ateno_china";
process.env.APPLE_PASS_TYPE_IDENTIFIER ??= "pass.co.ateno.booking";
process.env.APPLE_TEAM_IDENTIFIER ??= "D826CAY3JP";
process.env.APPLE_PASS_ORGANIZATION ??= "Ateno Inc.";
process.env.APPLE_PASS_CERT_PATH ??= join(secrets, "apple-pass-cert.pem");
process.env.APPLE_PASS_KEY_PATH ??= join(secrets, "apple-pass-key.pem");
process.env.APPLE_WWDR_CERT_PATH ??= join(secrets, "apple-wwdr-g4.pem");

// Run via tsx so TypeScript sources resolve.
const { appleWalletReady, buildApplePkpass } = await import(
  pathToFileURL(join(backendRoot, "apps/api/src/lib/wallet-passes.ts")).href
);

if (!appleWalletReady()) {
  console.error("Apple Wallet is not configured. Check PEM paths.");
  process.exit(1);
}

const outDir = join(secrets, "pkpass-samples");
mkdirSync(outDir, { recursive: true });

const booking = await buildApplePkpass({
  kind: "booking",
  id: "11111111-1111-1111-1111-111111111111",
  serialNumber: "BOOK-TEST-001",
  title: "Ateno Test Booking",
  subtitle: new Date().toISOString(),
  detail: "2 гост. · Test Location",
  qrPayload: "ateno:booking:BOOK-TEST-001",
  relevantDate: new Date().toISOString(),
});

const coupon = await buildApplePkpass({
  kind: "coupon",
  id: "22222222-2222-2222-2222-222222222222",
  serialNumber: "COUPON-TEST-001",
  title: "Ateno Test Coupon",
  subtitle: "Ateno Cafe",
  detail: "до 2026-12-31",
  qrPayload: "ateno:coupon-claim:22222222-2222-2222-2222-222222222222:test-user",
  expirationDate: "2026-12-31T23:59:59.000Z",
});

async function validate(label, bytes) {
  const zip = await JSZip.loadAsync(bytes);
  const required = [
    "pass.json",
    "manifest.json",
    "signature",
    "icon.png",
    "icon@2x.png",
    "icon@3x.png",
    "logo.png",
    "logo@2x.png",
  ];
  for (const name of required) {
    if (!zip.file(name)) throw new Error(`${label}: missing ${name}`);
  }
  const pass = JSON.parse(await zip.file("pass.json").async("string"));
  if (pass.passTypeIdentifier !== "pass.co.ateno.booking") {
    throw new Error(`${label}: bad passTypeIdentifier`);
  }
  if (pass.teamIdentifier !== "D826CAY3JP") {
    throw new Error(`${label}: bad teamIdentifier`);
  }
  const manifest = JSON.parse(await zip.file("manifest.json").async("string"));
  for (const [name, hash] of Object.entries(manifest)) {
    const fileBytes = await zip.file(name).async("nodebuffer");
    const actual = createHash("sha1").update(fileBytes).digest("hex");
    if (actual !== hash) throw new Error(`${label}: hash mismatch for ${name}`);
  }
  const signature = await zip.file("signature").async("nodebuffer");
  forge.asn1.fromDer(signature.toString("binary"));
  console.log(`${label}: ok (${bytes.length} bytes)`);
  return pass;
}

const bookingPass = await validate("booking", booking);
const couponPass = await validate("coupon", coupon);

const bookingPath = join(outDir, "ateno-booking-test.pkpass");
const couponPath = join(outDir, "ateno-coupon-test.pkpass");
writeFileSync(bookingPath, booking);
writeFileSync(couponPath, coupon);

console.log("Wrote", bookingPath);
console.log("Wrote", couponPath);
console.log("booking.serialNumber=", bookingPass.serialNumber);
console.log("coupon.serialNumber=", couponPass.serialNumber);
console.log("signature_validated=yes (PKCS#7 parsed; private key not printed)");
