ALTER TABLE planned_meals ADD COLUMN details jsonb;
CREATE INDEX planned_meals_plan ON planned_meals(meal_plan_id,scheduled_at);
CREATE TABLE plan_history (
  user_subject text NOT NULL REFERENCES users(subject), plan_id uuid NOT NULL REFERENCES meal_plans(id),
  revision integer NOT NULL, snapshot jsonb NOT NULL, created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY(user_subject,plan_id,revision)
);
CREATE TABLE grocery_lists (
  user_subject text NOT NULL REFERENCES users(subject), id uuid NOT NULL, revision integer NOT NULL,
  week varchar(10) NOT NULL, document jsonb NOT NULL, PRIMARY KEY(user_subject,id)
);
CREATE INDEX grocery_lists_owner_week ON grocery_lists(user_subject,week);
CREATE TABLE pantry_inventory (
  user_subject text PRIMARY KEY REFERENCES users(subject), revision integer NOT NULL, items jsonb NOT NULL
);
CREATE TABLE push_devices (
  installation uuid PRIMARY KEY, user_subject text NOT NULL REFERENCES users(subject),
  platform text NOT NULL CHECK(platform IN ('android','ios')), token text NOT NULL UNIQUE,
  enabled boolean NOT NULL DEFAULT true, updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX push_devices_owner ON push_devices(user_subject) WHERE enabled;
CREATE TABLE plan_push_events (
  id uuid PRIMARY KEY, user_subject text NOT NULL REFERENCES users(subject), week varchar(10) NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(), dispatched_at timestamptz
);
CREATE INDEX plan_push_pending ON plan_push_events(created_at) WHERE dispatched_at IS NULL;
