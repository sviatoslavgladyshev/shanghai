import { describe, expect, it } from "vitest";
import { formatMetroStationName } from "./business-metro.js";

describe("formatMetroStationName", () => {
  it("strips the standard subway suffix", () => {
    expect(formatMetroStationName("南京东路地铁站")).toBe("南京东路");
    expect(formatMetroStationName(" 豫园地铁站 ")).toBe("豫园");
  });

  it("keeps names without the suffix", () => {
    expect(formatMetroStationName("人民广场")).toBe("人民广场");
  });

  it("returns empty for blank input", () => {
    expect(formatMetroStationName("   ")).toBe("");
  });
});
