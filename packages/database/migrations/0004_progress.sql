ALTER TABLE weigh_ins ADD COLUMN revision integer NOT NULL DEFAULT 1;
CREATE TABLE progress_entries (
 user_subject varchar(255) NOT NULL REFERENCES users(subject), id uuid NOT NULL, kind text NOT NULL,
 day date NOT NULL, revision integer NOT NULL, value jsonb NOT NULL, recorded_at timestamptz NOT NULL DEFAULT now(),
 PRIMARY KEY(user_subject,id)
);
CREATE INDEX progress_owner_kind_day ON progress_entries(user_subject,kind,day);
CREATE UNIQUE INDEX progress_single_day ON progress_entries(user_subject,kind,day) WHERE kind IN ('day','checkin');
CREATE TABLE nutrition_target_history (
 user_subject varchar(255) NOT NULL REFERENCES users(subject),revision integer NOT NULL,
 effective_at timestamptz NOT NULL DEFAULT now(),targets jsonb NOT NULL,PRIMARY KEY(user_subject,revision)
);
CREATE INDEX target_history_effective ON nutrition_target_history(user_subject,effective_at);
INSERT INTO nutrition_target_history(user_subject,revision,targets) SELECT user_subject,revision,targets FROM nutrition_targets;
CREATE FUNCTION track_nutrition_targets() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 INSERT INTO nutrition_target_history(user_subject,revision,targets) VALUES(NEW.user_subject,NEW.revision,NEW.targets);
 RETURN NEW;
END $$;
CREATE TRIGGER nutrition_targets_changed AFTER INSERT OR UPDATE ON nutrition_targets FOR EACH ROW EXECUTE FUNCTION track_nutrition_targets();
