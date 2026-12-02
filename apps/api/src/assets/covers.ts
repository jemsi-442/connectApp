import { BadRequestException, Injectable, Logger, OnModuleDestroy, OnModuleInit, StreamableFile } from '@nestjs/common';
import { DeleteObjectCommand, GetObjectCommand, PutObjectCommand, S3Client } from '@aws-sdk/client-s3';
import { randomUUID } from 'node:crypto';
import { mkdir, readFile, rm, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import sharp = require('sharp');
import { Database } from '../database';

@Injectable()
export class Covers implements OnModuleInit, OnModuleDestroy {
  private readonly directory = process.env.MEDIA_DIR ?? '.media';
  private readonly bucket = process.env.MEDIA_BUCKET;
  private readonly s3 = this.bucket ? new S3Client({
    region: process.env.AWS_REGION ?? 'us-east-1',
    endpoint: process.env.MEDIA_ENDPOINT || undefined,
    forcePathStyle: Boolean(process.env.MEDIA_ENDPOINT),
  }) : undefined;
  private readonly logger = new Logger(Covers.name);
  private timer?: NodeJS.Timeout;
  private collecting = false;

  constructor(private readonly db: Database) {}

  onModuleInit() {
    this.timer = setInterval(() => void this.collect(), 10 * 60_000);
    this.timer.unref();
  }

  onModuleDestroy() {
    clearInterval(this.timer);
    this.s3?.destroy();
  }

  async store(input: Buffer) {
    let bytes: Buffer;
    try {
      const decoder = sharp(input, { limitInputPixels: 32_000_000 });
      const info = await decoder.metadata();
      if (!['jpeg', 'png', 'webp'].includes(info.format ?? '') || (info.pages ?? 1) > 1) {
        throw new Error('Unsupported image');
      }
      bytes = await decoder.rotate().resize(1280, 1280, { fit: 'inside', withoutEnlargement: true })
        .webp({ quality: 80 }).toBuffer();
    } catch {
      throw new BadRequestException('Choose a still JPEG, PNG or WebP photo of up to 32 megapixels.');
    }

    // Register each immutable object before writing bytes. Interrupted uploads and
    // replaced covers remain discoverable by the same cleanup query.
    const id = randomUUID();
    await this.db.coverObject.create({ data: { id } });
    if (this.s3) {
      await this.s3.send(new PutObjectCommand({
        Bucket: this.bucket, Key: `covers/${id}.webp`, Body: bytes, ContentType: 'image/webp',
      }));
    } else {
      await mkdir(this.directory, { recursive: true });
      await writeFile(join(this.directory, `${id}.webp`), bytes, { flag: 'wx' });
    }
    return id;
  }

  async read(id: string) {
    if (!this.s3) return new StreamableFile(await readFile(join(this.directory, `${id}.webp`)), { type: 'image/webp' });
    const object = await this.s3.send(new GetObjectCommand({ Bucket: this.bucket, Key: `covers/${id}.webp` }));
    return new StreamableFile(await object.Body!.transformToByteArray(), { type: 'image/webp' });
  }

  private async collect() {
    if (this.collecting) return;
    this.collecting = true;
    try {
      const unused = await this.db.coverObject.findMany({
        where: { listing: null, createdAt: { lt: new Date(Date.now() - 86_400_000) } },
        take: 100, orderBy: { createdAt: 'asc' }, select: { id: true },
      });
      for (const { id } of unused) {
        if (this.s3) {
          await this.s3.send(new DeleteObjectCommand({ Bucket: this.bucket, Key: `covers/${id}.webp` }));
        } else {
          await rm(join(this.directory, `${id}.webp`), { force: true });
        }
        await this.db.coverObject.deleteMany({ where: { id, listing: null } });
      }
    } catch (error) {
      this.logger.error('Cover cleanup failed', error instanceof Error ? error.stack : undefined);
    } finally {
      this.collecting = false;
    }
  }
}
