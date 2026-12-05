CREATE TABLE hevy_links (
 owner varchar(255) PRIMARY KEY REFERENCES users(subject) ON DELETE CASCADE,
 generation uuid NOT NULL, secret text NOT NULL, share boolean NOT NULL DEFAULT false,
 cursor_at timestamptz, last_ok timestamptz, failure text, lease uuid, lease_until timestamptz,
 next_sync timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX hevy_due ON hevy_links(next_sync);
CREATE TABLE hevy_auth_states (
 state_hash text PRIMARY KEY, owner varchar(255) NOT NULL UNIQUE REFERENCES users(subject) ON DELETE CASCADE,
 expires timestamptz NOT NULL
);
CREATE TABLE hevy_imports (
 owner varchar(255) NOT NULL REFERENCES hevy_links(owner) ON DELETE CASCADE, kind text NOT NULL, external_id text NOT NULL,
 observed_at timestamptz, document jsonb NOT NULL, PRIMARY KEY(owner,kind,external_id)
);
CREATE INDEX hevy_history ON hevy_imports(owner,kind,observed_at DESC);
CREATE TABLE platform_mirrors (
 owner varchar(255) PRIMARY KEY REFERENCES users(subject) ON DELETE CASCADE, consent uuid NOT NULL,
 device uuid NOT NULL, platform text NOT NULL, categories jsonb NOT NULL, days jsonb NOT NULL DEFAULT '[]', updated_at timestamptz NOT NULL DEFAULT now()
);
