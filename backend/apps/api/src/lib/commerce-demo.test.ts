import { describe, expect, it } from "vitest";
import {
  COMMERCE_DEMO_BUSINESS_IDS,
  COMMERCE_DEMO_BUSINESS_ID_SQL,
} from "./commerce-demo.js";

describe("commerce demo constants", () => {
  it("exposes the fixed seed business UUIDs", () => {
    expect(COMMERCE_DEMO_BUSINESS_IDS).toEqual([
      "10000000-0000-4000-8000-000000000001",
      "10000000-0000-4000-8000-000000000002",
    ]);
    expect(COMMERCE_DEMO_BUSINESS_ID_SQL).toContain("::uuid");
    expect(COMMERCE_DEMO_BUSINESS_ID_SQL).toContain(
      "10000000-0000-4000-8000-000000000001",
    );
  });
});
