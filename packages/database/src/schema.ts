import {sql} from 'drizzle-orm';
import { bigint } from 'drizzle-orm/pg-core';
import {boolean as pgBoolean,date} from 'drizzle-orm/pg-core';
import type { Food, FoodSnapshot, Nutrients } from '@healthos/contracts';
import { index, integer, jsonb, numeric, pgEnum, pgTable, primaryKey, text, timestamp, uniqueIndex, uuid, varchar } from 'drizzle-orm/pg-core';

export const planStatus = pgEnum('meal_plan_status', ['draft', 'published', 'archived']);
export const mealStatus = pgEnum('planned_meal_status', ['planned', 'consumed', 'skipped']);

export const users = pgTable('users', {
  mobileSyncRevision: bigint('mobile_sync_revision', { mode: 'bigint' }).notNull().default(0n),
  subject: varchar('subject', { length: 255 }).primaryKey(),
  createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  deletedAt: timestamp('deleted_at', { withTimezone: true }),
});

export const mealPlans = pgTable('meal_plans', {
  id: uuid('id').primaryKey(),
  userSubject: varchar('user_subject', { length: 255 }).notNull().references(() => users.subject),
  weekStartsOn: varchar('week_starts_on', { length: 10 }).notNull(),
  timeZone: varchar('time_zone', { length: 80 }).notNull(),
  title: varchar('title', { length: 180 }).notNull(),
  status: planStatus('status').notNull().default('draft'),
  revision: integer('revision').notNull().default(1),
  createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
}, (table) => [index('meal_plans_user_week_idx').on(table.userSubject, table.weekStartsOn)]);

export const plannedMeals = pgTable('planned_meals', {
  id: uuid('id').primaryKey(),
  mealPlanId: uuid('meal_plan_id').notNull().references(() => mealPlans.id, { onDelete: 'cascade' }),
  userSubject: varchar('user_subject', { length: 255 }).notNull().references(() => users.subject),
  scheduledAt: timestamp('scheduled_at', { withTimezone: true }).notNull(),
  timeZone: varchar('time_zone', { length: 80 }).notNull(),
  category: varchar('category', { length: 32 }).notNull(),
  name: varchar('name', { length: 180 }).notNull(),
  portionDescription: text('portion_description').notNull(),
  nutrients: jsonb('nutrients').$type<Nutrients>().notNull(),
  removedAt: timestamp('removed_at',{withTimezone:true}),
  details: jsonb('details').$type<import('@healthos/contracts').MealDetails>(),
  status: mealStatus('status').notNull().default('planned'),
  revision: integer('revision').notNull().default(1),
  createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
  updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
}, (table) => [index('planned_meals_user_scheduled_idx').on(table.userSubject, table.scheduledAt)]);

export const foodLogs = pgTable('food_logs', {
  mealOrigin:text('meal_origin'),
  voidedAt: timestamp('voided_at',{withTimezone:true}),
  sourceSnapshot: jsonb('source_snapshot').$type<FoodSnapshot>(),
  id: uuid('id').primaryKey(),
  userSubject: varchar('user_subject', { length: 255 }).notNull().references(() => users.subject),
  plannedMealId: uuid('planned_meal_id').references(() => plannedMeals.id),
  consumedAt: timestamp('consumed_at', { withTimezone: true }).notNull(),
  nameSnapshot: varchar('name_snapshot', { length: 180 }).notNull(),
  portionSnapshot: text('portion_snapshot').notNull(),
  nutrientsSnapshot: jsonb('nutrients_snapshot').$type<Nutrients>().notNull(),
  servings: numeric('servings').notNull(),
  note: text('note'),
  createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
}, (table) => [index('food_logs_user_consumed_idx').on(table.userSubject, table.consumedAt)]);

export const libraryFoods = pgTable('library_foods', {
  userSubject: varchar('user_subject', {length:255}).notNull().references(() => users.subject),
  id: uuid('id').notNull(), revision: integer('revision').notNull(),
  food: jsonb('food').$type<Food>().notNull(),
}, t => [primaryKey({columns:[t.userSubject,t.id]}),index('food_name_search').using('gin',sql`lower(${t.food}->>'name') gin_trgm_ops`)]);
export const nutritionTargets = pgTable('nutrition_targets', {
  userSubject: varchar('user_subject', {length:255}).primaryKey().references(() => users.subject),
  revision: integer('revision').notNull(), targets: jsonb('targets').$type<Nutrients>().notNull(),
});
export const weighIns = pgTable('weigh_ins', {
  revision: integer('revision').notNull().default(1),
  id: uuid('id').primaryKey(),
  userSubject: varchar('user_subject', { length: 255 }).notNull().references(() => users.subject),
  measuredAt: timestamp('measured_at', { withTimezone: true }).notNull(),
  kilograms: numeric('kilograms', { precision: 7, scale: 3 }).notNull(),
  note: text('note'),
  createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
}, (table) => [index('weigh_ins_user_measured_idx').on(table.userSubject, table.measuredAt)]);

export const idempotencyRecords = pgTable('idempotency_records', {
  userSubject: varchar('user_subject', { length: 255 }).notNull().references(() => users.subject),
  operation: varchar('operation', { length: 80 }).notNull(),
  key: varchar('key', { length: 120 }).notNull(),
  response: jsonb('response').notNull(),
  createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
}, (table) => [primaryKey({ columns: [table.userSubject, table.operation, table.key] })]);

export const auditLogs = pgTable('audit_logs', {
  id: uuid('id').primaryKey(),
  userSubject: varchar('user_subject', { length: 255 }).notNull().references(() => users.subject),
  requestId: varchar('request_id', { length: 255 }).notNull(),
  action: varchar('action', { length: 100 }).notNull(),
  entityType: varchar('entity_type', { length: 80 }).notNull(),
  entityId: varchar('entity_id', { length: 255 }).notNull(),
  summary: jsonb('summary').notNull(),
  createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
}, (table) => [index('audit_user_created_idx').on(table.userSubject, table.createdAt),index('audit_retention').on(table.createdAt)]);


export const planHistory = pgTable('plan_history', {
  userSubject: text('user_subject').notNull().references(() => users.subject),
  planId: uuid('plan_id').notNull().references(() => mealPlans.id),
  revision: integer('revision').notNull(), snapshot: jsonb('snapshot').notNull(),
  createdAt: timestamp('created_at',{withTimezone:true}).defaultNow().notNull(),
}, t => [primaryKey({columns:[t.userSubject,t.planId,t.revision]})]);
export const groceryLists = pgTable('grocery_lists', {
  userSubject: text('user_subject').notNull().references(() => users.subject),
  id: uuid('id').notNull(), revision: integer('revision').notNull(), week: varchar('week',{length:10}).notNull(),
  document: jsonb('document').$type<import('@healthos/contracts').GroceryList>().notNull(),
}, t=>[primaryKey({columns:[t.userSubject,t.id]}),index('grocery_lists_owner_week').on(t.userSubject,t.week)]);
export const pantryInventory = pgTable('pantry_inventory', {
  userSubject: text('user_subject').primaryKey().references(() => users.subject), revision: integer('revision').notNull(),
  items: jsonb('items').$type<import('@healthos/contracts').PantryItem[]>().notNull(),
});

export const progressEntries=pgTable('progress_entries',{
 userSubject:varchar('user_subject',{length:255}).notNull().references(()=>users.subject),id:uuid('id').notNull(),kind:text('kind').notNull(),
 day:date('day').notNull(),revision:integer('revision').notNull(),value:jsonb('value').$type<Record<string,unknown>>().notNull(),
 recordedAt:timestamp('recorded_at',{withTimezone:true}).defaultNow().notNull()
},t=>[primaryKey({columns:[t.userSubject,t.id]}),index('progress_owner_kind_day').on(t.userSubject,t.kind,t.day)]);
export const targetHistory=pgTable('nutrition_target_history',{
 userSubject:varchar('user_subject',{length:255}).notNull().references(()=>users.subject),revision:integer('revision').notNull(),
 effectiveAt:timestamp('effective_at',{withTimezone:true}).defaultNow().notNull(),targets:jsonb('targets').$type<Nutrients>().notNull()
},t=>[primaryKey({columns:[t.userSubject,t.revision]}),index('target_history_effective').on(t.userSubject,t.effectiveAt)]);

export const hevyLinks=pgTable('hevy_links',{
 owner:varchar('owner',{length:255}).primaryKey().references(()=>users.subject,{onDelete:'cascade'}),generation:uuid('generation').notNull(),secret:text('secret').notNull(),share:pgBoolean('share').notNull().default(false),
 cursorAt:timestamp('cursor_at',{withTimezone:true}),lastOk:timestamp('last_ok',{withTimezone:true}),failure:text('failure'),lease:uuid('lease'),leaseUntil:timestamp('lease_until',{withTimezone:true}),nextSync:timestamp('next_sync',{withTimezone:true}).notNull().defaultNow(),
},t=>[index('hevy_due').on(t.nextSync)]);
export const hevyAuthStates=pgTable('hevy_auth_states',{stateHash:text('state_hash').primaryKey(),owner:varchar('owner',{length:255}).notNull().unique().references(()=>users.subject,{onDelete:'cascade'}),expires:timestamp('expires',{withTimezone:true}).notNull()});
export const hevyImports=pgTable('hevy_imports',{owner:varchar('owner',{length:255}).notNull().references(()=>hevyLinks.owner,{onDelete:'cascade'}),kind:text('kind').notNull(),externalId:text('external_id').notNull(),observedAt:timestamp('observed_at',{withTimezone:true}),document:jsonb('document').$type<Record<string,unknown>>().notNull()},t=>[primaryKey({columns:[t.owner,t.kind,t.externalId]}),index('hevy_history').on(t.owner,t.kind,t.observedAt)]);
export const platformMirrors=pgTable('platform_mirrors',{owner:varchar('owner',{length:255}).primaryKey().references(()=>users.subject,{onDelete:'cascade'}),consent:uuid('consent').notNull(),device:uuid('device').notNull(),platform:text('platform').notNull(),categories:jsonb('categories').$type<string[]>().notNull(),days:jsonb('days').$type<import('@healthos/contracts').ActivityDay[]>().notNull(),updatedAt:timestamp('updated_at',{withTimezone:true}).notNull().defaultNow()});

export const wellnessEntries = pgTable('wellness_entries', {
  owner: varchar('owner',{length:255}).notNull().references(()=>users.subject,{onDelete:'cascade'}),
  id:uuid('id').notNull(), kind:text('kind').notNull(), day:date('day').notNull(),revision:integer('revision').notNull(),
  value:jsonb('value').$type<import('@healthos/contracts').WellnessValue>(),
  change:bigint('change',{mode:'number'}).notNull().default(sql`nextval('wellness_change_seq')`),
}, t=>[primaryKey({columns:[t.owner,t.id]}),uniqueIndex('wellness_owner_change').on(t.owner,t.change),index('wellness_history').on(t.owner,t.kind,t.day)]);

export const accountPrivacy = pgTable('account_privacy', {
  owner: varchar('owner',{length:255}).primaryKey().references(()=>users.subject,{onDelete:'cascade'}),
  assistantAccess: pgBoolean('assistant_access').notNull().default(false),
});
export const accountErasures = pgTable('account_erasures', {
  subjectHash:text('subject_hash').primaryKey(),
  pendingSubject:varchar('pending_subject',{length:255}),
  hadFiles:pgBoolean('had_files').notNull().default(false),
  requestedAt:timestamp('requested_at',{withTimezone:true}).notNull().defaultNow(),
  retryAfter:timestamp('retry_after',{withTimezone:true}).notNull().defaultNow(),
}, t=>[index('account_erasure_due').on(t.retryAfter).where(sql`${t.pendingSubject} is not null`)]);
