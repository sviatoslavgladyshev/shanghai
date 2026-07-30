import { existsSync, readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

describe("production static assets", () => {
  it("contains a valid local favicon source", () => {
    const favicon = path.join(process.cwd(), "public", "favicon.ico");
    expect(existsSync(favicon)).toBe(true);
    expect(readFileSync(favicon, "utf8")).toContain("<svg");
  });
  it("keeps Amplify auto sign-in and clears the pending signup password", () => {
    const source = readFileSync(
      path.join(process.cwd(), "lib", "auth-context.tsx"), "utf8",
    );
    expect(source).toContain("autoSignIn: true");
    expect(source).toContain("await autoSignIn()");
    expect(source).toContain("ateno.auth.pendingPassword");
    expect(source).toContain("clearPendingPassword()");
    expect(source).toContain("storePendingPassword(password)");
  });
});
