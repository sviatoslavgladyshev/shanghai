import { createHash } from "node:crypto";
import { mkdtempSync, writeFileSync, readFileSync, existsSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { afterAll, beforeEach, describe, expect, it, vi } from "vitest";
import JSZip from "jszip";
import forge from "node-forge";

const originalEnv = { ...process.env };

function applyEnv(overrides: Record<string, string | undefined>) {
  process.env = { ...originalEnv };
  for (const [key, value] of Object.entries(overrides)) {
    if (value === undefined) delete process.env[key];
    else process.env[key] = value;
  }
}

function baseDatabaseEnv() {
  return {
    DB_HOST: "localhost",
    DB_PORT: "5432",
    DB_NAME: "ateno_china",
    DB_USER: "ateno",
    DB_PASSWORD: "password",
    DB_SSL: "false",
    NODE_ENV: "test",
  };
}

beforeEach(() => {
  vi.resetModules();
  applyEnv({});
});

afterAll(() => {
  process.env = originalEnv;
});

describe("Apple Wallet pass generation", () => {
  it("reports not ready without certificates", async () => {
    applyEnv({
      ...baseDatabaseEnv(),
      APPLE_PASS_TYPE_IDENTIFIER: undefined,
      APPLE_PASS_CERT_PEM: undefined,
      APPLE_PASS_KEY_PEM: undefined,
      APPLE_WWDR_CERT_PEM: undefined,
      APPLE_PASS_CERT_PATH: undefined,
      APPLE_PASS_KEY_PATH: undefined,
      APPLE_WWDR_CERT_PATH: undefined,
    });
    const { appleWalletReady, walletStatus } = await import("./wallet-passes.js");
    expect(appleWalletReady()).toBe(false);
    expect(walletStatus().googleConfigured).toBe(false);
  });

  it("builds a signed booking and coupon .pkpass from local PEM paths", async () => {
    const homeSecrets = join(process.env.HOME || "", ".ateno-secrets");
    const certPath = join(homeSecrets, "apple-pass-cert.pem");
    const keyPath = join(homeSecrets, "apple-pass-key.pem");
    const wwdrPath = join(homeSecrets, "apple-wwdr-g4.pem");
    if (![certPath, keyPath, wwdrPath].every((path) => existsSync(path))) {
      // Local developer secrets are required for this integration test.
      return;
    }

    applyEnv({
      ...baseDatabaseEnv(),
      APPLE_PASS_TYPE_IDENTIFIER: "pass.co.ateno.booking",
      APPLE_TEAM_IDENTIFIER: "D826CAY3JP",
      APPLE_PASS_ORGANIZATION: "Ateno Inc.",
      APPLE_PASS_CERT_PATH: certPath,
      APPLE_PASS_KEY_PATH: keyPath,
      APPLE_WWDR_CERT_PATH: wwdrPath,
    });

    const { appleWalletReady, buildApplePkpass } = await import("./wallet-passes.js");
    expect(appleWalletReady()).toBe(true);

    const when = "пт, 31 июл. 2026 г. · 14:30";
    const bookingBytes = await buildApplePkpass({
      kind: "booking",
      id: "11111111-1111-1111-1111-111111111111",
      serialNumber: "BOOK-TEST-001",
      title: "Test Booking Venue",
      subtitle: when,
      dateLabel: "пт, 31 июл. 2026 г.",
      timeLabel: "14:30",
      guestsLabel: "2 гостя",
      locationLabel: "Main hall",
      detail: "2 гостя · Main hall",
      qrPayload: "ateno:booking:BOOK-TEST-001",
      relevantDate: "2026-07-31T06:30:00.000Z",
      expirationDate: "2026-08-01T06:30:00.000Z",
    });
    const couponBytes = await buildApplePkpass({
      kind: "coupon",
      id: "22222222-2222-2222-2222-222222222222",
      serialNumber: "22222222-2222-2222-2222-222222222222",
      title: "Test Coupon",
      subtitle: "Ateno Cafe",
      detail: "до 2026-12-31",
      qrPayload: "ateno:coupon-claim:22222222-2222-2222-2222-222222222222:user",
      expirationDate: "2026-12-31T23:59:59.000Z",
    });

    for (const [label, bytes] of [
      ["booking", bookingBytes],
      ["coupon", couponBytes],
    ] as const) {
      const zip = await JSZip.loadAsync(bytes);
      for (const required of [
        "pass.json",
        "manifest.json",
        "signature",
        "icon.png",
        "icon@2x.png",
        "icon@3x.png",
        "logo.png",
        "logo@2x.png",
      ]) {
        expect(zip.file(required), `${label} missing ${required}`).toBeTruthy();
      }

      const passJson = JSON.parse(await zip.file("pass.json")!.async("string"));
      expect(passJson.passTypeIdentifier).toBe("pass.co.ateno.booking");
      expect(passJson.teamIdentifier).toBe("D826CAY3JP");
      expect(passJson.organizationName).toBe("Ateno Inc.");
      expect(passJson.serialNumber).toBeTruthy();
      expect(passJson.barcodes?.[0]?.message).toBeTruthy();

      const manifest = JSON.parse(await zip.file("manifest.json")!.async("string")) as Record<
        string,
        string
      >;
      for (const [name, hash] of Object.entries(manifest)) {
        const fileBytes = await zip.file(name)!.async("nodebuffer");
        expect(createHash("sha1").update(fileBytes).digest("hex")).toBe(hash);
      }

      const signature = await zip.file("signature")!.async("nodebuffer");
      expect(signature.byteLength).toBeGreaterThan(64);
      // Parse PKCS#7 without printing private key material.
      const asn1 = forge.asn1.fromDer(signature.toString("binary"));
      expect(asn1).toBeTruthy();
      forge.pkcs7.messageFromAsn1(asn1);
    }

    const outDir = mkdtempSync(join(tmpdir(), "ateno-pkpass-"));
    writeFileSync(join(outDir, "booking.pkpass"), bookingBytes);
    writeFileSync(join(outDir, "coupon.pkpass"), couponBytes);
    // Touch outputs so local manual inspection can find them via env if needed.
    expect(readFileSync(join(outDir, "booking.pkpass")).byteLength).toBe(bookingBytes.byteLength);
  });
});
