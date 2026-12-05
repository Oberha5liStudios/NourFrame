CREATE SEQUENCE wellness_change_seq AS bigint;
CREATE TABLE wellness_entries (
  owner varchar(255) NOT NULL REFERENCES users(subject) ON DELETE CASCADE,
  id uuid NOT NULL, kind text NOT NULL, day date NOT NULL, revision integer NOT NULL,
  value jsonb, change bigint NOT NULL DEFAULT nextval('wellness_change_seq'),
  PRIMARY KEY (owner,id)
);
CREATE UNIQUE INDEX wellness_owner_change ON wellness_entries(owner,change);
CREATE INDEX wellness_history ON wellness_entries(owner,kind,day);
