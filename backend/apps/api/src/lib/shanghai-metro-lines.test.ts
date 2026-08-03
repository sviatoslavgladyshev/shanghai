import { describe, expect, it } from "vitest";
import { lookupMetroLines, parseMetroLineNumbers, resolveMetroLines } from "./shanghai-metro-lines.js";

describe("shanghai metro lines", () => {
  it("looks up East Nanjing Road", () => {
    expect(lookupMetroLines("East Nanjing Road Metro Station")).toEqual([2, 10]);
    expect(lookupMetroLines("南京东路")).toEqual([2, 10]);
  });

  it("parses AMap address line tokens", () => {
    expect(parseMetroLineNumbers("地铁2号线;地铁10号线")).toEqual([2, 10]);
  });

  it("merges station lookup with extra text", () => {
    expect(resolveMetroLines("Unknown Station", "地铁8号线")).toEqual([8]);
  });
});
