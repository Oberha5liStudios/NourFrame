ALTER TABLE users ADD COLUMN mobile_sync_revision bigint NOT NULL DEFAULT 0;
--> statement-breakpoint
CREATE FUNCTION mark_mobile_data_changed() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
  owner_id text;
  version bigint := txid_current();
BEGIN
  owner_id := CASE WHEN TG_OP = 'DELETE' THEN OLD.user_subject ELSE NEW.user_subject END;
  UPDATE users SET mobile_sync_revision = version
    WHERE subject = owner_id AND mobile_sync_revision <> version;
  RETURN NULL;
END;
$$;
--> statement-breakpoint
DO $$
DECLARE
  source text;
BEGIN
  FOREACH source IN ARRAY ARRAY['meal_plans','planned_meals','grocery_lists','pantry_inventory',
      'food_logs','library_foods','nutrition_targets','weigh_ins','progress_entries'] LOOP
    EXECUTE format('CREATE TRIGGER mobile_sync_changed AFTER INSERT OR UPDATE OR DELETE ON %I
      FOR EACH ROW EXECUTE FUNCTION mark_mobile_data_changed()', source);
  END LOOP;
END;
$$;
