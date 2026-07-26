import { existsSync, readFileSync } from "node:fs";
import { homedir } from "node:os";
import { resolve } from "node:path";

/** Expand ~ and normalize PEM content (including escaped newlines). */
export function resolvePem(
  pemValue?: string | null,
  filePath?: string | null
): string | null {
  const fromFile = readPemFile(filePath);
  if (fromFile) return fromFile;
  return normalizePem(pemValue);
}

export function normalizePem(value?: string | null): string | null {
  if (!value?.trim()) return null;
  return value.includes("\\n") ? value.replace(/\\n/g, "\n") : value;
}

function readPemFile(filePath?: string | null): string | null {
  if (!filePath?.trim()) return null;
  const expanded = expandHome(filePath.trim());
  const absolute = resolve(expanded);
  if (!existsSync(absolute)) {
    throw new Error(`PEM file not found: ${absolute}`);
  }
  const contents = readFileSync(absolute, "utf8").trim();
  return contents || null;
}

function expandHome(pathValue: string): string {
  if (pathValue === "~") return homedir();
  if (pathValue.startsWith("~/")) return resolve(homedir(), pathValue.slice(2));
  return pathValue;
}
