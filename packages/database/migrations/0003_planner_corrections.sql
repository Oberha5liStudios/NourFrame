ALTER TABLE planned_meals ADD COLUMN removed_at timestamptz;
ALTER TABLE food_logs ADD COLUMN voided_at timestamptz;
CREATE INDEX food_logs_active_planned ON food_logs(user_subject,planned_meal_id) WHERE voided_at IS NULL AND planned_meal_id IS NOT NULL;
INSERT INTO plan_history(user_subject,plan_id,revision,snapshot)
SELECT p.user_subject,p.id,p.revision,
 jsonb_build_object('plan',jsonb_build_object('id',p.id,'title',p.title,'weekStartsOn',p.week_starts_on,'timeZone',p.time_zone,'status',p.status,'revision',p.revision),
 'meals',coalesce((SELECT jsonb_agg(jsonb_build_object('id',m.id,'name',m.name,'scheduledAt',m.scheduled_at,'timeZone',m.time_zone,'status',m.status,'revision',m.revision,'category',m.category,'portionDescription',m.portion_description,'nutrients',m.nutrients,'details',m.details) ORDER BY scheduled_at) FROM planned_meals m WHERE m.meal_plan_id=p.id AND m.user_subject=p.user_subject),'[]'::jsonb))
FROM meal_plans p WHERE NOT EXISTS (SELECT 1 FROM plan_history h WHERE h.user_subject=p.user_subject AND h.plan_id=p.id AND h.revision=p.revision);
