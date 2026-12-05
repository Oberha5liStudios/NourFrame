import { createHash, randomUUID } from 'node:crypto';
import { DomainError, type UserContext } from '@healthos/domain';
import { and, eq } from 'drizzle-orm';
import type { createDatabase } from './repository.js';
import { users, auditLogs, idempotencyRecords } from './schema.js';
export type DB = ReturnType<typeof createDatabase>['db'];
export type Tx = Parameters<Parameters<DB['transaction']>[0]>[0];
export function mutation<T extends object>(
  db: DB,
  entityType: string,
  ctx: UserContext,
  operation: string,
  key: string,
  entityId: string,
  payload: object,
  action: (tx: Tx) => Promise<T>,
) {
  const fingerprint = createHash('sha256').update(JSON.stringify(payload)).digest('hex');
  return db.transaction(async (tx) => {
    await tx.insert(users).values({ subject: ctx.subject }).onConflictDoNothing();
    await tx
      .select({ subject: users.subject })
      .from(users)
      .where(eq(users.subject, ctx.subject))
      .for('update');
    const [receipt] = await tx
      .select()
      .from(idempotencyRecords)
      .where(
        and(
          eq(idempotencyRecords.userSubject, ctx.subject),
          eq(idempotencyRecords.operation, operation),
          eq(idempotencyRecords.key, key),
        ),
      );
    if (receipt) {
      const saved = receipt.response as { fingerprint: string; result: T };
      if (saved.fingerprint !== fingerprint)
        throw new DomainError('Mutation ID used with different input', 'CONFLICT');
      return saved.result;
    }
    const result = await action(tx);
    await tx
      .insert(idempotencyRecords)
      .values({ userSubject: ctx.subject, operation, key, response: { fingerprint, result } });
    await tx.insert(auditLogs).values({
      id: randomUUID(),
      userSubject: ctx.subject,
      requestId: ctx.requestId,
      action: operation,
      entityType,
      entityId,
      summary: {},
    });
    return result;
  });
}
