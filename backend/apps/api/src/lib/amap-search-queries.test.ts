import { describe, expect, it } from "vitest";
import {
  adjacentTypos,
  collapseRepeatedLetters,
  cyrillicToLatin,
  englishAddressToChineseVariants,
  expandAmapSearchQueries,
  hasCyrillic,
  looksLikeLatinAddress,
} from "./amap-search-queries.js";

describe("amap-search-queries", () => {
  it("detects cyrillic", () => {
    expect(hasCyrillic("кириллица")).toBe(true);
    expect(hasCyrillic("kirillitsa")).toBe(false);
  });

  it("transliterates Russian brand names to Latin", () => {
    expect(cyrillicToLatin("кириллица").toLowerCase()).toBe("kirillitsa");
    expect(cyrillicToLatin("борщ и компот").toLowerCase()).toContain("borshch");
    expect(cyrillicToLatin("борщ и компот").toLowerCase()).toContain("kompot");
  });

  it("collapses repeated letters for typo tolerance", () => {
    expect(collapseRepeatedLetters("kirillitsa")).toBe("kirilitsa");
  });

  it("expands cyrillic queries with latin + token variants", () => {
    const variants = expandAmapSearchQueries("кириллица");
    expect(variants[0]).toBe("кириллица");
    expect(variants.some((v) => v.toLowerCase() === "kirillitsa")).toBe(true);
    expect(variants.some((v) => v.toLowerCase() === "kirilitsa")).toBe(true);
  });

  it("expands multi-word cyrillic restaurant names", () => {
    const variants = expandAmapSearchQueries("борщ и компот");
    expect(variants).toContain("борщ и компот");
    expect(variants.some((v) => /borshch/i.test(v))).toBe(true);
    expect(variants.some((v) => /^компот$/i.test(v) || /^kompot$/i.test(v))).toBe(
      true,
    );
  });

  it("adds a few adjacent typos for latin queries", () => {
    expect(adjacentTypos("kirill").length).toBeGreaterThan(0);
    const variants = expandAmapSearchQueries("kirillitsa");
    expect(variants.some((v) => v.toLowerCase() === "kirilitsa")).toBe(true);
  });

  it("detects english street addresses", () => {
    expect(looksLikeLatinAddress("Nanjing West Road")).toBe(true);
    expect(looksLikeLatinAddress("265 Fangbang Middle Road")).toBe(true);
    expect(looksLikeLatinAddress("kirill")).toBe(false);
  });

  it("maps english street phrases to chinese", () => {
    expect(englishAddressToChineseVariants("Nanjing West Road")).toContain(
      "南京西路",
    );
    expect(englishAddressToChineseVariants("Huaihai Middle Road")).toContain(
      "淮海中路",
    );
    expect(
      englishAddressToChineseVariants("265 Fangbang Middle Road").some((v) =>
        v.includes("方浜中路"),
      ),
    ).toBe(true);
  });

  it("includes chinese street variants in expansion", () => {
    const variants = expandAmapSearchQueries("Nanjing West Road");
    expect(variants[0]).toBe("Nanjing West Road");
    expect(variants).toContain("南京西路");
  });
});
