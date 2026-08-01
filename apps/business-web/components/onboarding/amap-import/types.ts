export type MapConfig = {
  enabled: boolean;
  webKey: string | null;
  securityCode: string | null;
  searchEnabled: boolean;
};

export type MapSearchResult = {
  id: string;
  name: string;
  nameZh?: string | null;
  address: string;
  district?: string | null;
  city?: string | null;
  categoryName?: string | null;
  telephone?: string | null;
  latitude: number;
  longitude: number;
  distanceMeters?: number | null;
};

export type MapPoi = {
  amapPoiId: string;
  id?: string;
  name?: string;
  nameZh: string;
  nameEn?: string | null;
  address?: string;
  addressZh?: string | null;
  province?: string | null;
  city?: string | null;
  district?: string | null;
  township?: string | null;
  street?: string | null;
  streetNumber?: string | null;
  telephone?: string | null;
  categoryName?: string | null;
  amapTypeCode?: string | null;
  businessArea?: string | null;
  postcode?: string | null;
  openingHours?: string | null;
  latitude: number;
  longitude: number;
  importRawVersion?: string;
};

export type ImportDraft = {
  poi: MapSearchResult & {
    amapPoiId: string;
    addressZh?: string | null;
    openingHours?: string | null;
  };
  latitude: number;
  longitude: number;
  locationAdjustedByOwner: boolean;
  nameRu: string;
  nameZh: string;
  nameEn: string;
  category: string;
  contactEmail: string;
  descriptionRu: string;
  telegramHandle: string;
  whatsappNumber: string;
  wechatId: string;
  submitClaim: boolean;
  claimEvidence: string;
};
