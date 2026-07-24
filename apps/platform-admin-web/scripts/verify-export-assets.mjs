import { existsSync, readFileSync } from "node:fs";
import path from "node:path";

const outDir = path.join(process.cwd(), "out");
const faviconPath = path.join(outDir, "favicon.ico");
const indexPath = path.join(outDir, "index.html");

if (!existsSync(faviconPath)) {
  throw new Error("Missing static export asset: out/favicon.ico");
}

if (!existsSync(indexPath)) {
  throw new Error("Missing static export page: out/index.html");
}

const html = readFileSync(indexPath, "utf8");
if (!html.includes("favicon.ico")) {
  throw new Error("Exported HTML does not reference favicon.ico");
}

console.log("Verified static export favicon: out/favicon.ico");
