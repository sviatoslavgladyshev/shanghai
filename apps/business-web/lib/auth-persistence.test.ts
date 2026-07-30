import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

const setKeyValueStorage = vi.fn();

vi.mock("aws-amplify/auth/cognito", () => ({
  cognitoUserPoolsTokenProvider: { setKeyValueStorage },
}));
vi.mock("aws-amplify/utils", () => ({
  defaultStorage: { kind: "default" },
  sessionStorage: { kind: "session" },
}));

function memoryStorage(): Storage {
  const map = new Map<string, string>();
  return {
    get length() {
      return map.size;
    },
    clear() {
      map.clear();
    },
    getItem(key: string) {
      return map.has(key) ? map.get(key)! : null;
    },
    key(index: number) {
      return [...map.keys()][index] ?? null;
    },
    removeItem(key: string) {
      map.delete(key);
    },
    setItem(key: string, value: string) {
      map.set(key, value);
    },
  };
}

describe("auth persistence / remember me", () => {
  beforeEach(() => {
    vi.resetModules();
    setKeyValueStorage.mockClear();
    vi.stubGlobal("localStorage", memoryStorage());
    vi.stubGlobal("sessionStorage", memoryStorage());
  });

  afterEach(() => {
    vi.unstubAllGlobals();
  });

  it("defaults remember-me to on", async () => {
    const { readRememberMePreference } = await import("./auth-persistence");
    expect(readRememberMePreference()).toBe(true);
  });

  it("persists remember-me preference and email", async () => {
    const {
      clearRememberedEmail,
      readRememberedEmail,
      readRememberMePreference,
      writeRememberedEmail,
      writeRememberMePreference,
    } = await import("./auth-persistence");

    writeRememberMePreference(false);
    expect(readRememberMePreference()).toBe(false);
    writeRememberedEmail(" Owner@Example.COM ");
    expect(readRememberedEmail()).toBe("owner@example.com");
    clearRememberedEmail();
    expect(readRememberedEmail()).toBe("");
  });

  it("wires Amplify storage for remember-me on and off", async () => {
    const { applyAuthPersistence } = await import("./auth-persistence");
    const { defaultStorage, sessionStorage } = await import("aws-amplify/utils");

    applyAuthPersistence(true);
    expect(setKeyValueStorage).toHaveBeenCalledWith(defaultStorage);
    applyAuthPersistence(false);
    expect(setKeyValueStorage).toHaveBeenCalledWith(sessionStorage);
  });

  it("commits email only when remember-me is enabled", async () => {
    const {
      commitRememberedSignIn,
      readRememberedEmail,
      readRememberMePreference,
    } = await import("./auth-persistence");

    commitRememberedSignIn("user@example.com", true);
    expect(readRememberedEmail()).toBe("user@example.com");
    expect(readRememberMePreference()).toBe(true);

    commitRememberedSignIn("user@example.com", false);
    expect(readRememberedEmail()).toBe("");
    expect(readRememberMePreference()).toBe(false);
  });
});
