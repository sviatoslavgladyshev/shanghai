import { describe, expect, it } from "vitest";
import {
  isPlaceholderDisplayName,
  needsOwnerPersonName,
  splitPersonName,
} from "./display-name";

describe("splitPersonName", () => {
  it("uses the first token as first name", () => {
    expect(splitPersonName("Sviatoslav Gladyshev")).toEqual({
      firstName: "Sviatoslav",
      lastName: "Gladyshev",
    });
    expect(splitPersonName("Mary Ann Smith")).toEqual({
      firstName: "Mary",
      lastName: "Ann Smith",
    });
    expect(splitPersonName("Madonna")).toEqual({
      firstName: "Madonna",
      lastName: "",
    });
  });
});

describe("isPlaceholderDisplayName", () => {
  it("treats empty and email-derived values as placeholders", () => {
    expect(isPlaceholderDisplayName("")).toBe(true);
    expect(isPlaceholderDisplayName("john", "john@example.com")).toBe(true);
    expect(isPlaceholderDisplayName("john@example.com")).toBe(true);
    expect(isPlaceholderDisplayName("sztgxqrq6x")).toBe(true);
  });

  it("keeps real person names", () => {
    expect(isPlaceholderDisplayName("Sviatoslav")).toBe(false);
    expect(isPlaceholderDisplayName("李明")).toBe(false);
    expect(isPlaceholderDisplayName("alexander")).toBe(false);
  });
});

describe("needsOwnerPersonName", () => {
  it("requires both first and last name", () => {
    expect(
      needsOwnerPersonName({
        displayName: "Sviatoslav",
        lastName: "Gladyshev",
        email: "a@b.com",
      }),
    ).toBe(false);
    expect(
      needsOwnerPersonName({
        displayName: "Sviatoslav",
        lastName: "",
        email: "a@b.com",
      }),
    ).toBe(true);
    expect(
      needsOwnerPersonName({
        displayName: "",
        lastName: "Gladyshev",
        email: "a@b.com",
      }),
    ).toBe(true);
  });
});
