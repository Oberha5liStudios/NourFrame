CREATE TYPE "meal_plan_status" AS ENUM ('draft', 'published', 'archived');
CREATE TYPE "planned_meal_status" AS ENUM ('planned', 'consumed', 'skipped');
CREATE TABLE "users" (
  "subject" varchar(255) PRIMARY KEY,
  "created_at" timestamptz NOT NULL DEFAULT now(),
  "deleted_at" timestamptz
);
CREATE TABLE "meal_plans" (
  "id" uuid PRIMARY KEY,
  "user_subject" varchar(255) NOT NULL REFERENCES "users"("subject"),
  "week_starts_on" varchar(10) NOT NULL,
  "time_zone" varchar(80) NOT NULL,
  "title" varchar(180) NOT NULL,
  "status" meal_plan_status NOT NULL DEFAULT 'draft',
  "revision" integer NOT NULL DEFAULT 1,
  "created_at" timestamptz NOT NULL DEFAULT now(),
  "updated_at" timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX "meal_plans_user_week_idx" ON "meal_plans" ("user_subject", "week_starts_on");
CREATE TABLE "planned_meals" (
  "id" uuid PRIMARY KEY,
  "meal_plan_id" uuid NOT NULL REFERENCES "meal_plans"("id") ON DELETE CASCADE,
  "user_subject" varchar(255) NOT NULL REFERENCES "users"("subject"),
  "scheduled_at" timestamptz NOT NULL,
  "time_zone" varchar(80) NOT NULL,
  "category" varchar(32) NOT NULL,
  "name" varchar(180) NOT NULL,
  "portion_description" text NOT NULL,
  "nutrients" jsonb NOT NULL,
  "status" planned_meal_status NOT NULL DEFAULT 'planned',
  "revision" integer NOT NULL DEFAULT 1,
  "created_at" timestamptz NOT NULL DEFAULT now(),
  "updated_at" timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX "planned_meals_user_scheduled_idx" ON "planned_meals" ("user_subject", "scheduled_at");
CREATE TABLE "food_logs" (
  "id" uuid PRIMARY KEY,
  "user_subject" varchar(255) NOT NULL REFERENCES "users"("subject"),
  "planned_meal_id" uuid REFERENCES "planned_meals"("id"),
  "consumed_at" timestamptz NOT NULL,
  "name_snapshot" varchar(180) NOT NULL,
  "portion_snapshot" text NOT NULL,
  "nutrients_snapshot" jsonb NOT NULL,
  "servings" numeric(12,3) NOT NULL,
  "note" text,
  "created_at" timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX "food_logs_user_consumed_idx" ON "food_logs" ("user_subject", "consumed_at");
CREATE TABLE "weigh_ins" (
  "id" uuid PRIMARY KEY,
  "user_subject" varchar(255) NOT NULL REFERENCES "users"("subject"),
  "measured_at" timestamptz NOT NULL,
  "kilograms" numeric(7,3) NOT NULL,
  "note" text,
  "created_at" timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX "weigh_ins_user_measured_idx" ON "weigh_ins" ("user_subject", "measured_at");
CREATE TABLE "idempotency_records" (
  "user_subject" varchar(255) NOT NULL REFERENCES "users"("subject"),
  "operation" varchar(80) NOT NULL,
  "key" varchar(120) NOT NULL,
  "response" jsonb NOT NULL,
  "created_at" timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY ("user_subject", "operation", "key")
);
CREATE TABLE "audit_logs" (
  "id" uuid PRIMARY KEY,
  "user_subject" varchar(255) NOT NULL REFERENCES "users"("subject"),
  "request_id" varchar(255) NOT NULL,
  "action" varchar(100) NOT NULL,
  "entity_type" varchar(80) NOT NULL,
  "entity_id" varchar(255) NOT NULL,
  "summary" jsonb NOT NULL,
  "created_at" timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX "audit_user_created_idx" ON "audit_logs" ("user_subject", "created_at");

