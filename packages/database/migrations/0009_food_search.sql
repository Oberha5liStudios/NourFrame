CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE INDEX food_name_search ON library_foods USING gin (lower(food->>'name') gin_trgm_ops);
