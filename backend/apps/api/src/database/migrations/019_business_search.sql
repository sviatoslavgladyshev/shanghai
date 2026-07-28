-- Smart directory search: denormalized search_text + trigram index on businesses.

ALTER TABLE businesses
  ADD COLUMN IF NOT EXISTS search_text text
  GENERATED ALWAYS AS (
    lower(
      trim(
        both FROM
        coalesce(public_name, '') || ' ' ||
        coalesce(legal_name, '') || ' ' ||
        coalesce(category, '') || ' ' ||
        coalesce(city, '') || ' ' ||
        coalesce(address, '') || ' ' ||
        coalesce(description, '')
      )
    )
  ) STORED;

CREATE INDEX IF NOT EXISTS businesses_search_trgm_idx
  ON businesses USING gin (search_text gin_trgm_ops);
