import { existsSync, readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

describe("production static assets", () => {
  it("contains a valid local favicon source", () => {
    const favicon = path.join(process.cwd(), "public", "favicon.ico");
    expect(existsSync(favicon)).toBe(true);
    expect(readFileSync(favicon, "utf8")).toContain("<svg");
  });
  it("configures supported Amplify auto sign-in without retaining a password", () => {
    const source = readFileSync(
      path.join(process.cwd(), "lib", "auth-context.tsx"), "utf8",
    );
    expect(source).toContain("autoSignIn: true");
    expect(source).toContain("await autoSignIn()");
    expect(source).not.toMatch(/setItem\([^,]+,\s*password/);
  });
});
