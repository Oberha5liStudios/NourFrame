CREATE TABLE account_privacy (
  owner varchar(255) PRIMARY KEY REFERENCES users(subject) ON DELETE CASCADE,
  assistant_access boolean NOT NULL DEFAULT false
);
CREATE TABLE account_erasures (
  subject_hash text PRIMARY KEY,
  pending_subject varchar(255),
  had_files boolean NOT NULL DEFAULT false,
  requested_at timestamptz NOT NULL DEFAULT now(),
  retry_after timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX account_erasure_due ON account_erasures(retry_after) WHERE pending_subject IS NOT NULL;
-- Serializes first use and erasure, including requests that authenticated before erasure.
CREATE FUNCTION guard_nourframe_subject() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_advisory_xact_lock(hashtextextended(NEW.subject, 731));
  IF EXISTS (SELECT 1 FROM account_erasures WHERE subject_hash = encode(sha256(convert_to(NEW.subject,'UTF8')),'hex')) THEN
    RAISE EXCEPTION 'Account closed' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER check_account_open BEFORE INSERT ON users FOR EACH ROW EXECUTE FUNCTION guard_nourframe_subject();
CREATE INDEX audit_retention ON audit_logs(created_at);
