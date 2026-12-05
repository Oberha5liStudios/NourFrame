ALTER TABLE food_logs ADD COLUMN source_snapshot jsonb;
ALTER TABLE food_logs ALTER COLUMN servings TYPE numeric;
CREATE TABLE library_foods (
  user_subject varchar(255) NOT NULL REFERENCES users(subject),
  id uuid NOT NULL, revision integer NOT NULL CHECK (revision > 0), food jsonb NOT NULL,
  PRIMARY KEY (user_subject,id)
);
CREATE TABLE nutrition_targets (
  user_subject varchar(255) PRIMARY KEY REFERENCES users(subject),
  revision integer NOT NULL CHECK (revision > 0), targets jsonb NOT NULL
);
