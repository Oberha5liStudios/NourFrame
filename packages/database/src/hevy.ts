import { createCipheriv, createDecipheriv, createHash, randomBytes, randomUUID } from 'node:crypto';
import { and, eq, lte, sql, or, isNull, inArray } from 'drizzle-orm';
import { hevyWorkout, hevyEvent, hevyMeasurement, hevyRoutine, hevyTemplate } from '@healthos/contracts';
import { DomainError } from '@healthos/domain';
import type { DB, Tx } from './mutation.js';
import { users, hevyLinks as links, hevyImports as imports, hevyAuthStates as states } from './schema.js';

type Credentials =
  | { mode: 'key'; key: string }
  | { mode: 'oauth'; access: string; refresh: string; expires: number };
type Imported = {
  kind: string;
  externalId: string;
  observedAt: Date | null;
  document: Record<string, unknown>;
};
export interface HevyOptions {
  encryptionKey?: string | undefined;
  clientId?: string | undefined;
  clientSecret?: string | undefined;
  redirectUri?: string | undefined;
  fetcher?: typeof fetch;
}
class ProviderFailure extends Error {
  constructor(
    readonly reason: string,
    readonly delay = 15 * 60000,
  ) {
    super(reason);
  }
}
const digest = (s: string) => createHash('sha256').update(s).digest('hex');
export class HevyService {
  private key: Buffer | undefined;
  private http: typeof fetch;
  constructor(
    private db: DB,
    private options: HevyOptions = {},
  ) {
    if (options.encryptionKey) {
      const b = Buffer.from(options.encryptionKey, 'base64');
      if (b.length !== 32) throw Error('HEVY_ENCRYPTION_KEY must encode 32 bytes');
      this.key = b;
    }
    this.http = options.fetcher ?? fetch;
  }
  get enabled() {
    return !!this.key;
  }
  get oauthEnabled() {
    return (
      this.enabled && !!this.options.clientId && !!this.options.clientSecret && !!this.options.redirectUri
    );
  }
  private seal(owner: string, value: Credentials) {
    if (!this.key) throw new DomainError('Hevy is disabled on this server.', 'VALIDATION');
    const iv = randomBytes(12),
      c = createCipheriv('aes-256-gcm', this.key, iv);
    c.setAAD(Buffer.from(owner));
    const encrypted = Buffer.concat([c.update(JSON.stringify(value), 'utf8'), c.final()]);
    return [iv, c.getAuthTag(), encrypted].map((b) => b.toString('base64')).join('.');
  }
  private open(owner: string, secret: string): Credentials {
    const [iv, tag, body] = secret.split('.').map((x) => Buffer.from(x, 'base64'));
    const c = createDecipheriv('aes-256-gcm', this.key!, iv!);
    c.setAAD(Buffer.from(owner));
    c.setAuthTag(tag!);
    return JSON.parse(Buffer.concat([c.update(body!), c.final()]).toString());
  }
  async status(owner: string) {
    const [r] = await this.db
      .select({
        generation: links.generation,
        lastSync: links.lastOk,
        failure: links.failure,
        leaseUntil: links.leaseUntil,
        share: links.share,
      })
      .from(links)
      .where(eq(links.owner, owner));
    return {
      enabled: this.enabled,
      oauthEnabled: this.oauthEnabled,
      connected: !!r,
      generation: r?.generation ?? null,
      lastSync: r?.lastSync ?? null,
      failure: r?.failure ?? null,
      syncing: !!r?.leaseUntil && +r.leaseUntil > Date.now(),
      share: r?.share ?? false,
    };
  }
  private async request(url: URL, init: RequestInit) {
    let r: Response;
    try {
      r = await this.http(url, { ...init, redirect: 'error', signal: AbortSignal.timeout(15000) });
    } catch {
      throw new ProviderFailure('unavailable');
    }
    if (!r.ok) {
      if (r.status === 401 || r.status === 403 || (r.status === 400 && url.pathname === '/api/token'))
        throw new ProviderFailure('reconnect', 86400000);
      if (r.status === 429) {
        const h = r.headers.get('retry-after');
        const wait = h && /^\d+$/.test(h) ? Number(h) * 1000 : h ? Date.parse(h) - Date.now() : 60000;
        throw new ProviderFailure('rate_limited', Math.max(60000, Number.isFinite(wait) ? wait : 60000));
      }
      throw new ProviderFailure('unavailable');
    }
    const data: unknown = await r.json();
    if (!data || typeof data !== 'object' || Array.isArray(data))
      throw new ProviderFailure('invalid_response');
    return data as Record<string, unknown>;
  }
  private get(path: string, c: Credentials, params: Record<string, string>) {
    const url = new URL('/v1/' + path, 'https://api.hevyapp.com');
    url.search = new URLSearchParams(params).toString();
    return this.request(url, {
      headers: c.mode === 'key' ? { 'api-key': c.key } : { Authorization: 'Bearer ' + c.access },
    });
  }
  private async token(params: Record<string, string>, prior?: string): Promise<Credentials> {
    const data = await this.request(new URL('https://hevy.com/api/token'), {
      method: 'POST',
      body: new URLSearchParams({
        ...params,
        client_id: this.options.clientId!,
        client_secret: this.options.clientSecret!,
      }),
    });
    const refresh = data.refresh_token ?? prior;
    if (
      typeof data.access_token !== 'string' ||
      typeof refresh !== 'string' ||
      typeof data.expires_in !== 'number'
    )
      throw new ProviderFailure('reconnect');
    return {
      mode: 'oauth',
      access: data.access_token,
      refresh,
      expires: Date.now() + data.expires_in * 1000,
    };
  }
  private async link(tx: Tx, owner: string, credentials: Credentials) {
    await tx.insert(users).values({ subject: owner }).onConflictDoNothing();
    await tx.delete(links).where(eq(links.owner, owner));
    await tx.insert(links).values({ owner, generation: randomUUID(), secret: this.seal(owner, credentials) });
  }
  async connect(owner: string, key: string) {
    if (!this.enabled) throw new DomainError('Hevy is disabled on this server.', 'VALIDATION');
    const c: Credentials = { mode: 'key', key };
    try {
      await this.get('workouts/count', c, {});
    } catch (e) {
      throw new DomainError(
        e instanceof ProviderFailure && e.reason === 'reconnect'
          ? 'Hevy did not accept that key. Check your Pro account and key.'
          : 'Hevy is temporarily unavailable.',
        'VALIDATION',
      );
    }
    await this.db.transaction(async (tx) => {
      await tx.delete(states).where(eq(states.owner, owner));
      await this.link(tx, owner, c);
    });
    return this.status(owner);
  }
  async startOAuth(owner: string) {
    if (!this.oauthEnabled) throw new DomainError('Hevy OAuth is not configured.', 'VALIDATION');
    const state = randomBytes(32).toString('base64url');
    await this.db.transaction(async (tx) => {
      await tx.insert(users).values({ subject: owner }).onConflictDoNothing();
      await tx.delete(states).where(or(eq(states.owner, owner), lte(states.expires, new Date())));
      await tx
        .insert(states)
        .values({ owner, stateHash: digest(state), expires: new Date(Date.now() + 600000) });
    });
    const url = new URL('https://hevy.com/oauth/authorize');
    url.search = new URLSearchParams({
      client_id: this.options.clientId!,
      redirect_uri: this.options.redirectUri!,
      state,
    }).toString();
    return { url: String(url) };
  }
  async finishOAuth(state: string, code: string) {
    if (!this.oauthEnabled) throw new DomainError('Hevy OAuth is disabled.', 'VALIDATION');
    await this.db.transaction(async (tx) => {
      const [r] = await tx
        .delete(states)
        .where(and(eq(states.stateHash, digest(state)), sql`${states.expires}>now()`))
        .returning();
      if (!r) throw new DomainError('Connection request expired. Start again in NourFrame.', 'VALIDATION');
      let c: Credentials;
      try {
        c = await this.token({
          grant_type: 'authorization_code',
          code,
          redirect_uri: this.options.redirectUri!,
        });
      } catch {
        throw new DomainError('Hevy authorization failed. Start again in NourFrame.', 'VALIDATION');
      }
      await this.link(tx, r.owner, c);
    });
  }
  async disconnect(owner: string, generation?: string) {
    await this.db.transaction(async (tx) => {
      if (!generation) await tx.delete(states).where(eq(states.owner, owner));
      await tx
        .delete(links)
        .where(and(eq(links.owner, owner), generation ? eq(links.generation, generation) : undefined));
    });
    return this.status(owner);
  }
  async sharing(owner: string, share: boolean) {
    await this.db.update(links).set({ share }).where(eq(links.owner, owner));
    return this.status(owner);
  }
  private async pages<T>(
    path: string,
    field: string,
    size: number,
    c: Credentials,
    parse: (v: unknown) => T,
    params: Record<string, string> = {},
  ) {
    const list: T[] = [];
    for (let page = 1; ; page++) {
      const data = await this.get(path, c, { ...params, page: String(page), pageSize: String(size) });
      if (
        !Array.isArray(data[field]) ||
        data.page !== page ||
        !Number.isSafeInteger(data.page_count) ||
        Number(data.page_count) < 0
      )
        throw new ProviderFailure('invalid_response');
      list.push(...data[field].map(parse));
      if (page >= Number(data.page_count)) return list;
    }
  }
  async sync(owner: string, scheduled = false) {
    if (!this.enabled) return this.status(owner);
    const lease = randomUUID();
    const [r] = await this.db
      .update(links)
      .set({ lease, leaseUntil: new Date(Date.now() + 600000) })
      .where(
        and(
          eq(links.owner, owner),
          or(isNull(links.leaseUntil), lte(links.leaseUntil, new Date())),
          scheduled
            ? lte(links.nextSync, new Date())
            : or(
                isNull(links.failure),
                sql`${links.failure}<>'rate_limited'`,
                lte(links.nextSync, new Date()),
              ),
        ),
      )
      .returning();
    if (!r) return this.status(owner);
    const active = and(eq(links.owner, owner), eq(links.generation, r.generation), eq(links.lease, lease));
    try {
      const start = new Date();
      let c = this.open(owner, r.secret);
      if (c.mode === 'oauth' && c.expires < Date.now() + 120000) {
        c = await this.token({ grant_type: 'refresh_token', refresh_token: c.refresh }, c.refresh);
        if (
          !(
            await this.db
              .update(links)
              .set({ secret: this.seal(owner, c) })
              .where(active)
              .returning({ owner: links.owner })
          ).length
        )
          return this.status(owner);
      }
      const written = new Map<string, Imported>(),
        deleted = new Set<string>();
      const add = (kind: string, id: string, at: string | null, value: Record<string, unknown>) =>
        written.set(kind + '/' + id, {
          kind,
          externalId: id,
          observedAt: at ? new Date(at) : null,
          document: value,
        });
      if (!r.cursorAt)
        for (const w of await this.pages('workouts', 'workouts', 10, c, (v) => hevyWorkout.parse(v)))
          add('workout', w.id, w.start_time, w);
      const events = await this.pages('workouts/events', 'events', 10, c, (v) => hevyEvent.parse(v), {
        since: new Date(+(r.cursorAt ?? start) - 60000).toISOString(),
      });
      const eventAt = (e: (typeof events)[number]) =>
        Date.parse(e.type === 'updated' ? e.workout.updated_at : e.deleted_at);
      for (const e of events.sort((a, b) => eventAt(a) - eventAt(b) || (a.type === 'deleted' ? 1 : -1))) {
        if (e.type === 'updated') {
          deleted.delete(e.workout.id);
          add('workout', e.workout.id, e.workout.start_time, e.workout);
        } else {
          written.delete('workout/' + e.id);
          deleted.add(e.id);
        }
      }
      for (const x of await this.pages('routines', 'routines', 10, c, (v) => hevyRoutine.parse(v)))
        add('routine', x.id, null, x);
      for (const x of await this.pages('exercise_templates', 'exercise_templates', 100, c, (v) =>
        hevyTemplate.parse(v),
      ))
        add('exercise', x.id, null, x);
      for (const x of await this.pages('body_measurements', 'body_measurements', 10, c, (v) =>
        hevyMeasurement.parse(v),
      ))
        add('measurement', x.date, x.date, x);
      await this.db.transaction(async (tx) => {
        if (!(await tx.select({ owner: links.owner }).from(links).where(active).for('update')).length) return;
        await tx
          .delete(imports)
          .where(
            and(eq(imports.owner, owner), inArray(imports.kind, ['routine', 'exercise', 'measurement'])),
          );
        if (deleted.size)
          await tx
            .delete(imports)
            .where(
              and(
                eq(imports.owner, owner),
                eq(imports.kind, 'workout'),
                inArray(imports.externalId, [...deleted]),
              ),
            );
        const rows = [...written.values()].map((v) => ({ ...v, owner }));
        for (let i = 0; i < rows.length; i += 250)
          await tx
            .insert(imports)
            .values(rows.slice(i, i + 250))
            .onConflictDoUpdate({
              target: [imports.owner, imports.kind, imports.externalId],
              set: { document: sql`excluded.document`, observedAt: sql`excluded.observed_at` },
            });
        await tx
          .update(links)
          .set({
            cursorAt: start,
            lastOk: new Date(),
            failure: null,
            lease: null,
            leaseUntil: null,
            nextSync: new Date(Date.now() + 6 * 3600000),
          })
          .where(active);
      });
    } catch (e) {
      const failure = e instanceof ProviderFailure ? e : new ProviderFailure('sync_failed');
      await this.db
        .update(links)
        .set({
          failure: failure.reason,
          lease: null,
          leaseUntil: null,
          nextSync: new Date(Date.now() + failure.delay),
        })
        .where(active);
    }
    return this.status(owner);
  }
  async synchronizeDue() {
    if (!this.enabled) return;
    const rows = await this.db
      .select({ owner: links.owner })
      .from(links)
      .where(
        and(lte(links.nextSync, new Date()), or(isNull(links.leaseUntil), lte(links.leaseUntil, new Date()))),
      )
      .orderBy(links.nextSync)
      .limit(5);
    for (const r of rows) await this.sync(r.owner, true);
  }
}
