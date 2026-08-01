process.env.NODE_ENV ??= "test";
process.env.DB_HOST ??= "localhost";
process.env.DB_USER ??= "ateno";
process.env.DB_PASSWORD ??= "ateno";
process.env.DB_NAME ??= "ateno";

import { describe, expect, it } from "vitest";

const {
  normalizePoiDetail,
  normalizePoiHit,
  normalizeTelephone,
  normalizeTipHit,
  nullIfEmpty,
  parseLocation,
  AMAP_METRO_STATION_TYPE,
} = await import("./amap.js");

describe("amap normalization", () => {
  it("exposes the subway station type code", () => {
    expect(AMAP_METRO_STATION_TYPE).toBe("150500");
  });
  it("parses and validates coordinates", () => {
    expect(parseLocation("121.5,31.2")).toEqual({
      longitude: 121.5,
      latitude: 31.2,
    });
    expect(parseLocation("999,31")).toBeNull();
    expect(parseLocation("")).toBeNull();
  });

  it("normalizes empty strings to null", () => {
    expect(nullIfEmpty("  ")).toBeNull();
    expect(nullIfEmpty("上海")).toBe("上海");
    expect(nullIfEmpty(201)).toBe("201");
  });

  it("normalizes telephone arrays", () => {
    expect(normalizeTelephone(["021-123", " 13800000000 "])).toBe(
      "021-123;13800000000",
    );
    expect(normalizeTelephone("")).toBeNull();
  });

  it("maps search POI hits", () => {
    const hit = normalizePoiHit({
      id: "B001",
      name: "外滩",
      address: "中山东一路",
      cityname: "上海市",
      adname: "黄浦区",
      location: "121.4905,31.2403",
      type: "风景名胜",
      tel: "021-0000",
      distance: "120",
    });
    expect(hit).toMatchObject({
      id: "B001",
      name: "外滩",
      city: "上海市",
      district: "黄浦区",
      telephone: "021-0000",
      distanceMeters: 120,
      latitude: 31.2403,
      longitude: 121.4905,
    });
  });

  it("maps detail POI without inventing English name", () => {
    const detail = normalizePoiDetail({
      id: "B001",
      name: "外滩",
      address: "中山东一路",
      pname: "上海市",
      cityname: "上海市",
      adname: "黄浦区",
      location: "121.4905,31.2403",
      type: "风景名胜;景点",
      typecode: "110000",
      tel: [],
    });
    expect(detail?.nameEn).toBeNull();
    expect(detail?.telephone).toBeNull();
    expect(detail?.amapPoiId).toBe("B001");
    expect(detail?.importRawVersion).toContain("place/detail");
  });

  it("rejects detail without coordinates", () => {
    expect(
      normalizePoiDetail({
        id: "B001",
        name: "外滩",
        location: "bad",
      }),
    ).toBeNull();
  });

  it("maps input tips that resolve to a POI", () => {
    const hit = normalizeTipHit({
      id: "B0FFFKR",
      name: "KIRILLITSA西里尔俄罗斯餐厅",
      district: "黄浦区",
      address: "南京东路",
      location: "121.48,31.23",
      city: "上海市",
    });
    expect(hit).toMatchObject({
      id: "B0FFFKR",
      name: "KIRILLITSA西里尔俄罗斯餐厅",
      city: "上海市",
      district: "黄浦区",
      latitude: 31.23,
      longitude: 121.48,
    });
  });

  it("skips tips without a POI id or coordinates", () => {
    expect(
      normalizeTipHit({
        id: [],
        name: "kirill",
        location: [],
      }),
    ).toBeNull();
    expect(
      normalizeTipHit({
        id: "B001",
        name: "kirill",
        location: [],
      }),
    ).toBeNull();
  });

  it("handles numeric upstream fields without crashing", () => {
    const detail = normalizePoiDetail({
      id: "B002",
      name: "测试餐厅",
      address: ["延安西路", 201 as unknown as string],
      pname: "上海市",
      cityname: "上海市",
      adname: "长宁区",
      location: "121.4000,31.2000",
      type: "餐饮服务",
      typecode: 500100 as unknown as string,
      postcode: 200051 as unknown as string,
      streetNumber: 88 as unknown as string,
      tel: [13800138000 as unknown as string],
    });

    expect(detail).toMatchObject({
      amapPoiId: "B002",
      addressZh: "延安西路201",
      amapTypeCode: "500100",
      postcode: "200051",
      streetNumber: "88",
      telephone: "13800138000",
    });
  });
});
