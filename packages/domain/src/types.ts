import type { Nutrients } from '@healthos/contracts';

export interface UserContext {
  clientId?: string;
  displayName?: string;
  subject: string;
  scopes: ReadonlySet<string>;
  requestId: string;
}

export interface MealPlanRecord {
  id: string;
  userSubject: string;
  weekStartsOn: string;
  timeZone: string;
  title: string;
  status: 'draft' | 'published';
  revision: number;
  createdAt: string;
}

export interface PlannedMealRecord {
  id: string;
  mealPlanId: string;
  userSubject: string;
  scheduledAt: string;
  timeZone: string;
  category: string;
  name: string;
  portionDescription: string;
  nutrients: Nutrients;
  status: 'planned' | 'consumed' | 'skipped';
  revision: number;
}

export interface FoodLogRecord {
  id: string;
  userSubject: string;
  plannedMealId: string | null;
  consumedAt: string;
  nameSnapshot: string;
  portionSnapshot: string;
  nutrientsSnapshot: Nutrients;
  servings: number;
  note: string | null;
  createdAt: string;
}

export interface WeighInRecord {
  id: string;
  userSubject: string;
  measuredAt: string;
  kilograms: number;
  note: string | null;
  createdAt: string;
}

export class DomainError extends Error {
  constructor(
    message: string,
    readonly code: 'NOT_FOUND' | 'CONFLICT' | 'FORBIDDEN' | 'VALIDATION',
  ) {
    super(message);
    this.name = 'DomainError';
  }
}

