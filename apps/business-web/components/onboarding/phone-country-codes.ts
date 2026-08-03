/** ITU-T E.164 country calling codes for phone inputs. */

export type PhoneCountryCode = {
  id: string;
  dial: string;
  name: string;
  maxDigits: number;
};

function flagEmoji(iso: string): string {
  return [...iso.toUpperCase()]
    .map((char) => String.fromCodePoint(127397 + char.charCodeAt(0)))
    .join("");
}

export function countryFlag(country: PhoneCountryCode): string {
  return flagEmoji(country.id);
}

export function countryLabel(country: PhoneCountryCode): string {
  return `${flagEmoji(country.id)} ${country.name} (+${country.dial})`;
}

/** Closed-control label: flag + dial only (no country name). */
export function countryCompactLabel(country: PhoneCountryCode): string {
  return `${flagEmoji(country.id)} +${country.dial}`;
}

/** Generic national formatting: groups of 3–4 digits. */
export function formatNationalGeneric(digits: string): string {
  if (digits.length <= 4) return digits;
  const parts: string[] = [];
  let i = 0;
  // First group 3 if odd-ish length works better for many locales; else 4.
  const first = digits.length % 3 === 1 ? 4 : 3;
  parts.push(digits.slice(0, Math.min(first, digits.length)));
  i = parts[0]!.length;
  while (i < digits.length) {
    parts.push(digits.slice(i, i + 3));
    i += 3;
  }
  return parts.filter(Boolean).join(" ");
}

const SPECIAL_FORMATTERS: Record<string, (digits: string) => string> = {
  CN: (d) => {
    if (d.length <= 3) return d;
    if (d.length <= 7) return `${d.slice(0, 3)} ${d.slice(3)}`;
    return `${d.slice(0, 3)} ${d.slice(3, 7)} ${d.slice(7, 11)}`;
  },
  RU: (d) => {
    if (d.length <= 3) return d;
    if (d.length <= 6) return `${d.slice(0, 3)} ${d.slice(3)}`;
    if (d.length <= 8) return `${d.slice(0, 3)} ${d.slice(3, 6)}-${d.slice(6)}`;
    return `${d.slice(0, 3)} ${d.slice(3, 6)}-${d.slice(6, 8)}-${d.slice(8, 10)}`;
  },
  KZ: (d) => SPECIAL_FORMATTERS.RU!(d),
  US: (d) => {
    if (d.length <= 3) return d;
    if (d.length <= 6) return `(${d.slice(0, 3)}) ${d.slice(3)}`;
    return `(${d.slice(0, 3)}) ${d.slice(3, 6)}-${d.slice(6, 10)}`;
  },
  CA: (d) => SPECIAL_FORMATTERS.US!(d),
  GB: (d) => {
    if (d.length <= 4) return d;
    if (d.length <= 7) return `${d.slice(0, 4)} ${d.slice(4)}`;
    return `${d.slice(0, 4)} ${d.slice(4, 7)} ${d.slice(7, 10)}`;
  },
  HK: (d) => (d.length <= 4 ? d : `${d.slice(0, 4)} ${d.slice(4, 8)}`),
  SG: (d) => (d.length <= 4 ? d : `${d.slice(0, 4)} ${d.slice(4, 8)}`),
  JP: (d) => {
    if (d.length <= 2) return d;
    if (d.length <= 6) return `${d.slice(0, 2)} ${d.slice(2)}`;
    return `${d.slice(0, 2)} ${d.slice(2, 6)} ${d.slice(6, 10)}`;
  },
  KR: (d) => {
    if (d.length <= 2) return d;
    if (d.length <= 6) return `${d.slice(0, 2)} ${d.slice(2)}`;
    return `${d.slice(0, 2)} ${d.slice(2, 6)} ${d.slice(6, 10)}`;
  },
  FR: (d) => {
    const parts = [];
    for (let i = 0; i < d.length; i += 2) parts.push(d.slice(i, i + 2));
    return parts.join(" ");
  },
  DE: (d) => {
    if (d.length <= 3) return d;
    if (d.length <= 7) return `${d.slice(0, 3)} ${d.slice(3)}`;
    return `${d.slice(0, 3)} ${d.slice(3, 7)} ${d.slice(7, 11)}`;
  },
  IN: (d) => (d.length <= 5 ? d : `${d.slice(0, 5)} ${d.slice(5, 10)}`),
  AU: (d) => {
    if (d.length <= 3) return d;
    if (d.length <= 6) return `${d.slice(0, 3)} ${d.slice(3)}`;
    return `${d.slice(0, 3)} ${d.slice(3, 6)} ${d.slice(6, 9)}`;
  },
  TW: (d) => {
    if (d.length <= 3) return d;
    if (d.length <= 6) return `${d.slice(0, 3)} ${d.slice(3)}`;
    return `${d.slice(0, 3)} ${d.slice(3, 6)} ${d.slice(6, 9)}`;
  },
};

export function formatNationalForCountry(
  id: string,
  digits: string,
): string {
  const special = SPECIAL_FORMATTERS[id];
  return special ? special(digits) : formatNationalGeneric(digits);
}

/**
 * Full country calling-code list. Pinned markets first, then A–Z by name.
 * Dial codes follow ITU-T / common mobile usage (maxDigits ≈ mobile length).
 */
const ALL_CODES: PhoneCountryCode[] = [
  { id: "CN", dial: "86", name: "China", maxDigits: 11 },
  { id: "RU", dial: "7", name: "Russia", maxDigits: 10 },
  { id: "US", dial: "1", name: "United States", maxDigits: 10 },
  { id: "HK", dial: "852", name: "Hong Kong", maxDigits: 8 },
  { id: "TW", dial: "886", name: "Taiwan", maxDigits: 9 },
  { id: "SG", dial: "65", name: "Singapore", maxDigits: 8 },
  { id: "GB", dial: "44", name: "United Kingdom", maxDigits: 10 },
  { id: "DE", dial: "49", name: "Germany", maxDigits: 11 },
  { id: "FR", dial: "33", name: "France", maxDigits: 9 },
  { id: "JP", dial: "81", name: "Japan", maxDigits: 10 },
  { id: "KR", dial: "82", name: "South Korea", maxDigits: 10 },
  { id: "AF", dial: "93", name: "Afghanistan", maxDigits: 9 },
  { id: "AL", dial: "355", name: "Albania", maxDigits: 9 },
  { id: "DZ", dial: "213", name: "Algeria", maxDigits: 9 },
  { id: "AD", dial: "376", name: "Andorra", maxDigits: 6 },
  { id: "AO", dial: "244", name: "Angola", maxDigits: 9 },
  { id: "AG", dial: "1268", name: "Antigua and Barbuda", maxDigits: 7 },
  { id: "AR", dial: "54", name: "Argentina", maxDigits: 10 },
  { id: "AM", dial: "374", name: "Armenia", maxDigits: 8 },
  { id: "AU", dial: "61", name: "Australia", maxDigits: 9 },
  { id: "AT", dial: "43", name: "Austria", maxDigits: 10 },
  { id: "AZ", dial: "994", name: "Azerbaijan", maxDigits: 9 },
  { id: "BS", dial: "1242", name: "Bahamas", maxDigits: 7 },
  { id: "BH", dial: "973", name: "Bahrain", maxDigits: 8 },
  { id: "BD", dial: "880", name: "Bangladesh", maxDigits: 10 },
  { id: "BB", dial: "1246", name: "Barbados", maxDigits: 7 },
  { id: "BY", dial: "375", name: "Belarus", maxDigits: 9 },
  { id: "BE", dial: "32", name: "Belgium", maxDigits: 9 },
  { id: "BZ", dial: "501", name: "Belize", maxDigits: 7 },
  { id: "BJ", dial: "229", name: "Benin", maxDigits: 8 },
  { id: "BT", dial: "975", name: "Bhutan", maxDigits: 8 },
  { id: "BO", dial: "591", name: "Bolivia", maxDigits: 8 },
  { id: "BA", dial: "387", name: "Bosnia and Herzegovina", maxDigits: 8 },
  { id: "BW", dial: "267", name: "Botswana", maxDigits: 8 },
  { id: "BR", dial: "55", name: "Brazil", maxDigits: 11 },
  { id: "BN", dial: "673", name: "Brunei", maxDigits: 7 },
  { id: "BG", dial: "359", name: "Bulgaria", maxDigits: 9 },
  { id: "BF", dial: "226", name: "Burkina Faso", maxDigits: 8 },
  { id: "BI", dial: "257", name: "Burundi", maxDigits: 8 },
  { id: "CV", dial: "238", name: "Cabo Verde", maxDigits: 7 },
  { id: "KH", dial: "855", name: "Cambodia", maxDigits: 9 },
  { id: "CM", dial: "237", name: "Cameroon", maxDigits: 9 },
  { id: "CA", dial: "1", name: "Canada", maxDigits: 10 },
  { id: "CF", dial: "236", name: "Central African Republic", maxDigits: 8 },
  { id: "TD", dial: "235", name: "Chad", maxDigits: 8 },
  { id: "CL", dial: "56", name: "Chile", maxDigits: 9 },
  { id: "CO", dial: "57", name: "Colombia", maxDigits: 10 },
  { id: "KM", dial: "269", name: "Comoros", maxDigits: 7 },
  { id: "CG", dial: "242", name: "Congo", maxDigits: 9 },
  { id: "CD", dial: "243", name: "Congo (DRC)", maxDigits: 9 },
  { id: "CR", dial: "506", name: "Costa Rica", maxDigits: 8 },
  { id: "CI", dial: "225", name: "Côte d'Ivoire", maxDigits: 10 },
  { id: "HR", dial: "385", name: "Croatia", maxDigits: 9 },
  { id: "CU", dial: "53", name: "Cuba", maxDigits: 8 },
  { id: "CY", dial: "357", name: "Cyprus", maxDigits: 8 },
  { id: "CZ", dial: "420", name: "Czechia", maxDigits: 9 },
  { id: "DK", dial: "45", name: "Denmark", maxDigits: 8 },
  { id: "DJ", dial: "253", name: "Djibouti", maxDigits: 8 },
  { id: "DM", dial: "1767", name: "Dominica", maxDigits: 7 },
  { id: "DO", dial: "1809", name: "Dominican Republic", maxDigits: 7 },
  { id: "EC", dial: "593", name: "Ecuador", maxDigits: 9 },
  { id: "EG", dial: "20", name: "Egypt", maxDigits: 10 },
  { id: "SV", dial: "503", name: "El Salvador", maxDigits: 8 },
  { id: "GQ", dial: "240", name: "Equatorial Guinea", maxDigits: 9 },
  { id: "ER", dial: "291", name: "Eritrea", maxDigits: 7 },
  { id: "EE", dial: "372", name: "Estonia", maxDigits: 8 },
  { id: "SZ", dial: "268", name: "Eswatini", maxDigits: 8 },
  { id: "ET", dial: "251", name: "Ethiopia", maxDigits: 9 },
  { id: "FJ", dial: "679", name: "Fiji", maxDigits: 7 },
  { id: "FI", dial: "358", name: "Finland", maxDigits: 10 },
  { id: "GA", dial: "241", name: "Gabon", maxDigits: 8 },
  { id: "GM", dial: "220", name: "Gambia", maxDigits: 7 },
  { id: "GE", dial: "995", name: "Georgia", maxDigits: 9 },
  { id: "GH", dial: "233", name: "Ghana", maxDigits: 9 },
  { id: "GR", dial: "30", name: "Greece", maxDigits: 10 },
  { id: "GD", dial: "1473", name: "Grenada", maxDigits: 7 },
  { id: "GT", dial: "502", name: "Guatemala", maxDigits: 8 },
  { id: "GN", dial: "224", name: "Guinea", maxDigits: 9 },
  { id: "GW", dial: "245", name: "Guinea-Bissau", maxDigits: 7 },
  { id: "GY", dial: "592", name: "Guyana", maxDigits: 7 },
  { id: "HT", dial: "509", name: "Haiti", maxDigits: 8 },
  { id: "HN", dial: "504", name: "Honduras", maxDigits: 8 },
  { id: "HU", dial: "36", name: "Hungary", maxDigits: 9 },
  { id: "IS", dial: "354", name: "Iceland", maxDigits: 7 },
  { id: "IN", dial: "91", name: "India", maxDigits: 10 },
  { id: "ID", dial: "62", name: "Indonesia", maxDigits: 11 },
  { id: "IR", dial: "98", name: "Iran", maxDigits: 10 },
  { id: "IQ", dial: "964", name: "Iraq", maxDigits: 10 },
  { id: "IE", dial: "353", name: "Ireland", maxDigits: 9 },
  { id: "IL", dial: "972", name: "Israel", maxDigits: 9 },
  { id: "IT", dial: "39", name: "Italy", maxDigits: 10 },
  { id: "JM", dial: "1876", name: "Jamaica", maxDigits: 7 },
  { id: "JO", dial: "962", name: "Jordan", maxDigits: 9 },
  { id: "KZ", dial: "7", name: "Kazakhstan", maxDigits: 10 },
  { id: "KE", dial: "254", name: "Kenya", maxDigits: 9 },
  { id: "KI", dial: "686", name: "Kiribati", maxDigits: 8 },
  { id: "KW", dial: "965", name: "Kuwait", maxDigits: 8 },
  { id: "KG", dial: "996", name: "Kyrgyzstan", maxDigits: 9 },
  { id: "LA", dial: "856", name: "Laos", maxDigits: 9 },
  { id: "LV", dial: "371", name: "Latvia", maxDigits: 8 },
  { id: "LB", dial: "961", name: "Lebanon", maxDigits: 8 },
  { id: "LS", dial: "266", name: "Lesotho", maxDigits: 8 },
  { id: "LR", dial: "231", name: "Liberia", maxDigits: 8 },
  { id: "LY", dial: "218", name: "Libya", maxDigits: 9 },
  { id: "LI", dial: "423", name: "Liechtenstein", maxDigits: 7 },
  { id: "LT", dial: "370", name: "Lithuania", maxDigits: 8 },
  { id: "LU", dial: "352", name: "Luxembourg", maxDigits: 9 },
  { id: "MO", dial: "853", name: "Macao", maxDigits: 8 },
  { id: "MG", dial: "261", name: "Madagascar", maxDigits: 9 },
  { id: "MW", dial: "265", name: "Malawi", maxDigits: 9 },
  { id: "MY", dial: "60", name: "Malaysia", maxDigits: 10 },
  { id: "MV", dial: "960", name: "Maldives", maxDigits: 7 },
  { id: "ML", dial: "223", name: "Mali", maxDigits: 8 },
  { id: "MT", dial: "356", name: "Malta", maxDigits: 8 },
  { id: "MH", dial: "692", name: "Marshall Islands", maxDigits: 7 },
  { id: "MR", dial: "222", name: "Mauritania", maxDigits: 8 },
  { id: "MU", dial: "230", name: "Mauritius", maxDigits: 8 },
  { id: "MX", dial: "52", name: "Mexico", maxDigits: 10 },
  { id: "FM", dial: "691", name: "Micronesia", maxDigits: 7 },
  { id: "MD", dial: "373", name: "Moldova", maxDigits: 8 },
  { id: "MC", dial: "377", name: "Monaco", maxDigits: 8 },
  { id: "MN", dial: "976", name: "Mongolia", maxDigits: 8 },
  { id: "ME", dial: "382", name: "Montenegro", maxDigits: 8 },
  { id: "MA", dial: "212", name: "Morocco", maxDigits: 9 },
  { id: "MZ", dial: "258", name: "Mozambique", maxDigits: 9 },
  { id: "MM", dial: "95", name: "Myanmar", maxDigits: 9 },
  { id: "NA", dial: "264", name: "Namibia", maxDigits: 9 },
  { id: "NR", dial: "674", name: "Nauru", maxDigits: 7 },
  { id: "NP", dial: "977", name: "Nepal", maxDigits: 10 },
  { id: "NL", dial: "31", name: "Netherlands", maxDigits: 9 },
  { id: "NZ", dial: "64", name: "New Zealand", maxDigits: 9 },
  { id: "NI", dial: "505", name: "Nicaragua", maxDigits: 8 },
  { id: "NE", dial: "227", name: "Niger", maxDigits: 8 },
  { id: "NG", dial: "234", name: "Nigeria", maxDigits: 10 },
  { id: "MK", dial: "389", name: "North Macedonia", maxDigits: 8 },
  { id: "NO", dial: "47", name: "Norway", maxDigits: 8 },
  { id: "OM", dial: "968", name: "Oman", maxDigits: 8 },
  { id: "PK", dial: "92", name: "Pakistan", maxDigits: 10 },
  { id: "PW", dial: "680", name: "Palau", maxDigits: 7 },
  { id: "PS", dial: "970", name: "Palestine", maxDigits: 9 },
  { id: "PA", dial: "507", name: "Panama", maxDigits: 8 },
  { id: "PG", dial: "675", name: "Papua New Guinea", maxDigits: 8 },
  { id: "PY", dial: "595", name: "Paraguay", maxDigits: 9 },
  { id: "PE", dial: "51", name: "Peru", maxDigits: 9 },
  { id: "PH", dial: "63", name: "Philippines", maxDigits: 10 },
  { id: "PL", dial: "48", name: "Poland", maxDigits: 9 },
  { id: "PT", dial: "351", name: "Portugal", maxDigits: 9 },
  { id: "QA", dial: "974", name: "Qatar", maxDigits: 8 },
  { id: "RO", dial: "40", name: "Romania", maxDigits: 9 },
  { id: "RW", dial: "250", name: "Rwanda", maxDigits: 9 },
  { id: "KN", dial: "1869", name: "Saint Kitts and Nevis", maxDigits: 7 },
  { id: "LC", dial: "1758", name: "Saint Lucia", maxDigits: 7 },
  { id: "VC", dial: "1784", name: "Saint Vincent and the Grenadines", maxDigits: 7 },
  { id: "WS", dial: "685", name: "Samoa", maxDigits: 7 },
  { id: "SM", dial: "378", name: "San Marino", maxDigits: 10 },
  { id: "ST", dial: "239", name: "Sao Tome and Principe", maxDigits: 7 },
  { id: "SA", dial: "966", name: "Saudi Arabia", maxDigits: 9 },
  { id: "SN", dial: "221", name: "Senegal", maxDigits: 9 },
  { id: "RS", dial: "381", name: "Serbia", maxDigits: 9 },
  { id: "SC", dial: "248", name: "Seychelles", maxDigits: 7 },
  { id: "SL", dial: "232", name: "Sierra Leone", maxDigits: 8 },
  { id: "SK", dial: "421", name: "Slovakia", maxDigits: 9 },
  { id: "SI", dial: "386", name: "Slovenia", maxDigits: 8 },
  { id: "SB", dial: "677", name: "Solomon Islands", maxDigits: 7 },
  { id: "SO", dial: "252", name: "Somalia", maxDigits: 8 },
  { id: "ZA", dial: "27", name: "South Africa", maxDigits: 9 },
  { id: "SS", dial: "211", name: "South Sudan", maxDigits: 9 },
  { id: "ES", dial: "34", name: "Spain", maxDigits: 9 },
  { id: "LK", dial: "94", name: "Sri Lanka", maxDigits: 9 },
  { id: "SD", dial: "249", name: "Sudan", maxDigits: 9 },
  { id: "SR", dial: "597", name: "Suriname", maxDigits: 7 },
  { id: "SE", dial: "46", name: "Sweden", maxDigits: 9 },
  { id: "CH", dial: "41", name: "Switzerland", maxDigits: 9 },
  { id: "SY", dial: "963", name: "Syria", maxDigits: 9 },
  { id: "TJ", dial: "992", name: "Tajikistan", maxDigits: 9 },
  { id: "TZ", dial: "255", name: "Tanzania", maxDigits: 9 },
  { id: "TH", dial: "66", name: "Thailand", maxDigits: 9 },
  { id: "TL", dial: "670", name: "Timor-Leste", maxDigits: 8 },
  { id: "TG", dial: "228", name: "Togo", maxDigits: 8 },
  { id: "TO", dial: "676", name: "Tonga", maxDigits: 7 },
  { id: "TT", dial: "1868", name: "Trinidad and Tobago", maxDigits: 7 },
  { id: "TN", dial: "216", name: "Tunisia", maxDigits: 8 },
  { id: "TR", dial: "90", name: "Turkey", maxDigits: 10 },
  { id: "TM", dial: "993", name: "Turkmenistan", maxDigits: 8 },
  { id: "TV", dial: "688", name: "Tuvalu", maxDigits: 6 },
  { id: "UG", dial: "256", name: "Uganda", maxDigits: 9 },
  { id: "UA", dial: "380", name: "Ukraine", maxDigits: 9 },
  { id: "AE", dial: "971", name: "United Arab Emirates", maxDigits: 9 },
  { id: "UY", dial: "598", name: "Uruguay", maxDigits: 8 },
  { id: "UZ", dial: "998", name: "Uzbekistan", maxDigits: 9 },
  { id: "VU", dial: "678", name: "Vanuatu", maxDigits: 7 },
  { id: "VA", dial: "379", name: "Vatican City", maxDigits: 10 },
  { id: "VE", dial: "58", name: "Venezuela", maxDigits: 10 },
  { id: "VN", dial: "84", name: "Vietnam", maxDigits: 9 },
  { id: "YE", dial: "967", name: "Yemen", maxDigits: 9 },
  { id: "ZM", dial: "260", name: "Zambia", maxDigits: 9 },
  { id: "ZW", dial: "263", name: "Zimbabwe", maxDigits: 9 },
];

const PINNED_IDS = [
  "CN",
  "RU",
  "US",
  "HK",
  "TW",
  "SG",
  "GB",
  "DE",
  "FR",
  "JP",
  "KR",
] as const;

function buildOrderedCountries(): PhoneCountryCode[] {
  const byId = new Map(ALL_CODES.map((c) => [c.id, c]));
  const pinned = PINNED_IDS.map((id) => byId.get(id)!).filter(Boolean);
  const pinnedSet = new Set<string>(PINNED_IDS);
  const rest = ALL_CODES.filter((c) => !pinnedSet.has(c.id)).sort((a, b) =>
    a.name.localeCompare(b.name),
  );
  return [...pinned, ...rest];
}

export const PHONE_COUNTRIES: PhoneCountryCode[] = buildOrderedCountries();
