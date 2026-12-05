import { createHash } from 'node:crypto';
import {
  S3Client, ListObjectVersionsCommand, DeleteObjectsCommand,
  HeadBucketCommand,
  CreateBucketCommand,
  type BucketLocationConstraint,
  GetBucketPolicyCommand,
  GetBucketAclCommand,
  PutObjectCommand,
  GetObjectCommand,
} from '@aws-sdk/client-s3';
import { attachmentSchema, type Attachment } from '@healthos/contracts';
import { requireMobile, type ProgressService } from '@healthos/database';
import { DomainError, type UserContext } from '@healthos/domain';
import { z } from 'zod';
import type { FastifyInstance } from 'fastify';
import type { AccessTokenVerifier, Environment } from '@healthos/configuration';
const hash = (bytes: Buffer | string) => createHash('sha256').update(bytes).digest('hex');
export class ProgressFiles {
  private client: S3Client;
  constructor(
    private bucket: string,
    endpoint: string,
    private region: string,
    accessKeyId: string,
    secretAccessKey: string,
  ) {
    this.client = new S3Client({
      endpoint,
      region,
      credentials: { accessKeyId, secretAccessKey },
      forcePathStyle: true,
      maxAttempts: 2,
      requestHandler: { connectionTimeout: 5000, requestTimeout: 30000 },
    });
  }
  static configured(env: Environment) {
    return env.S3_BUCKET && env.S3_ENDPOINT && env.S3_ACCESS_KEY && env.S3_SECRET_KEY
      ? new ProgressFiles(env.S3_BUCKET, env.S3_ENDPOINT, env.S3_REGION, env.S3_ACCESS_KEY, env.S3_SECRET_KEY)
      : undefined;
  }
  private async privateBucket() {
    const Bucket = this.bucket;
    // This dedicated bucket uses owner-only ACLs and no resource policy. Application access is via authenticated IAM credentials.
    try {
      await this.client.send(new GetBucketPolicyCommand({ Bucket }));
      throw Error('Progress bucket has a resource policy');
    } catch (error) {
      if (!(error instanceof Error) || error.name !== 'NoSuchBucketPolicy') throw error;
    }
    const acl = await this.client.send(new GetBucketAclCommand({ Bucket }));
    // MinIO returns blank canonical IDs for its single owner grant.
    const grants = acl.Grants ?? [],
      owner = acl.Owner;
    const ownerOnly =
      owner != null &&
      grants.length === 1 &&
      grants[0]?.Permission === 'FULL_CONTROL' &&
      grants[0]?.Grantee?.Type === 'CanonicalUser' &&
      (grants[0].Grantee.ID ?? '') === (owner.ID ?? '');
    if (!ownerOnly) throw Error('Private bucket required');
  }
  async initialize() {
    const Bucket = this.bucket;
    try {
      await this.client.send(new HeadBucketCommand({ Bucket }));
    } catch (error) {
      if (!(error instanceof Error) || !['NotFound', 'NoSuchBucket'].includes(error.name)) throw error;
      await this.client.send(
        new CreateBucketCommand({
          Bucket,
          ...(this.region === 'us-east-1'
            ? {}
            : { CreateBucketConfiguration: { LocationConstraint: this.region as BucketLocationConstraint } }),
        }),
      );
    }
    await this.privateBucket();
  }
  private key(ctx: UserContext, a: Attachment) {
    return [hash(ctx.subject), a.id, a.sha256].join('/');
  }
  async put(ctx: UserContext, a: Attachment, bytes: Buffer) {
    await this.privateBucket();
    await this.client.send(
      new PutObjectCommand({
        Bucket: this.bucket,
        Key: this.key(ctx, a),
        Body: bytes,
        ContentType: a.mime,
      }),
    );
  }
  async eraseAccount(subject:string){
    await this.privateBucket();
    const Bucket=this.bucket,Prefix=hash(subject)+'/';
    // Always restart at the first page after deletion, including old object versions.
    for(;;){
      const page=await this.client.send(new ListObjectVersionsCommand({Bucket,Prefix,MaxKeys:500}));
      const objects=[...(page.Versions??[]),...(page.DeleteMarkers??[])].map(o=>({Key:o.Key!,VersionId:o.VersionId}));
      if(!objects.length)return;
      const removed=await this.client.send(new DeleteObjectsCommand({Bucket,Delete:{Objects:objects,Quiet:true}}));
      if(removed.Errors?.length)throw Error('Private attachment cleanup pending');
    }
  }
  async get(ctx: UserContext, a: Attachment) {
    await this.privateBucket();
    const r = await this.client.send(new GetObjectCommand({ Bucket: this.bucket, Key: this.key(ctx, a) }));
    return Buffer.from(await r.Body!.transformToByteArray());
  }
}
export function registerFiles(
  app: FastifyInstance,
  service: ProgressService,
  verify: AccessTokenVerifier,
  files?: ProgressFiles,
) {
  const where = z.object({ id: z.uuid() });
  const unavailable = {
    error: 'STORAGE_UNAVAILABLE',
    message: 'Private file storage is unavailable.',
  };
  app.addContentTypeParser(
    'application/octet-stream',
    { parseAs: 'buffer', bodyLimit: 12 * 1024 * 1024 },
    (_, body, done) => done(null, body),
  );
  app.put(
    '/v1/progress/files/:id',
    {
      bodyLimit: 12 * 1024 * 1024,
      onRequest: async (r) => {
        requireMobile(await verify.verify(r.headers.authorization, r.id, ['health:write']));
      },
    },
    async (req, reply) => {
      const ctx = await verify.verify(req.headers.authorization, req.id, ['health:write']);
      const { id } = where.parse(req.params),
        q = z.object({ date: z.iso.date(), kind: z.enum(['photo', 'report']) }).parse(req.query);
      const b = req.body;
      if (!Buffer.isBuffer(b)) return reply.code(415).send({ error: 'Expected binary file' });
      const mime =
        b.subarray(0, 5).toString() === '%PDF-'
          ? 'application/pdf'
          : b.subarray(0, 8).equals(Buffer.from('89504e470d0a1a0a', 'hex'))
            ? 'image/png'
            : b.subarray(0, 3).equals(Buffer.from('ffd8ff', 'hex'))
              ? 'image/jpeg'
              : 'unknown';
      const a = attachmentSchema.parse({
        ...q,
        id,
        mime,
        bytes: b.length,
        sha256: hash(b),
      });
      if (!files) return reply.code(503).send(unavailable);
      try {
        return await service.saveFile(ctx, a, () => files.put(ctx, a, b));
      } catch (error) {
        if (error instanceof DomainError) throw error;
        return reply.code(503).send(unavailable);
      }
    },
  );
  app.get('/v1/progress/files/:id', async (req, reply) => {
    const ctx = await verify.verify(req.headers.authorization, req.id, ['health:read']);
    requireMobile(ctx);
    const a = await service.file(ctx, where.parse(req.params).id);
    if (!files) return reply.code(503).send(unavailable);
    try {
      return reply
        .header('Cache-Control', 'private, no-store')
        .header('Content-Disposition', 'attachment')
        .type(a.mime)
        .send(await files.get(ctx, a));
    } catch {
      return reply.code(503).send(unavailable);
    }
  });
}
