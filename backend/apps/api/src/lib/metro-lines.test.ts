import { describe, expect, it } from "vitest";
import {
  lookupMetroLines,
  parseMetroLineNumbers,
  resolveMetroLines,
} from "./metro-lines.js";

describe("metro lines (multi-city)", () => {
  it("parses AMap address line tokens for any city", () => {
    expect(parseMetroLineNumbers("地铁2号线;地铁10号线")).toEqual([2, 10]);
    expect(parseMetroLineNumbers("北京地铁1号线;地铁5号线")).toEqual([1, 5]);
  });

  it("looks up East Nanjing Road as Shanghai fallback", () => {
    expect(lookupMetroLines("East Nanjing Road Metro Station")).toEqual([2, 10]);
  });

  it("prefers AMap address tokens over station name", () => {
    expect(resolveMetroLines("Unknown Station", "地铁8号线")).toEqual([8]);
  });
});
