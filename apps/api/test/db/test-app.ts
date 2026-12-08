/**
 * Shared setup for the database tests: boots the whole API the way main.ts
 * does (global prefix, validation and error filter) so each spec talks to it
 * over HTTP.
 */
import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import request from 'supertest';

import { AppModule } from '../../src/app.module.js';
import { ApiExceptionFilter } from '../../src/common/api-exception.filter.js';
import { passwordHash } from '../../src/identity/identity.service.js';
import { PrismaService } from '../../src/prisma/prisma.service.js';

export async function createDbTestApp(): Promise<INestApplication> {
  const module = await Test.createTestingModule({
    imports: [AppModule],
  }).compile();
  const app = module.createNestApplication();
  app.setGlobalPrefix('api/v1');
  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
    }),
  );
  app.useGlobalFilters(new ApiExceptionFilter());
  await app.init();
  return app;
}

/**
 * Signs each test account in over HTTP with the shared test password and
 * returns its token, by the same keys.
 */
export async function signInAll<K extends string>(
  app: INestApplication,
  ids: Record<K, string>,
  password = 'test-password-123',
): Promise<Record<K, string>> {
  const db = app.get(PrismaService);
  const tokens = {} as Record<K, string>;
  for (const key of Object.keys(ids) as K[]) {
    const { username } = await db.platformAccount.findUniqueOrThrow({
      where: { id: ids[key] },
    });
    const login = await request(app.getHttpServer())
      .post('/api/v1/identity/login')
      .send({ username, password })
      .expect(201);
    tokens[key] = login.body.token;
  }
  return tokens;
}

/**
 * A fictional, active platform account that signs in with the shared test
 * password. [prefix] keeps each spec's usernames apart.
 */
export function testAccount(
  prefix: string,
  id: string,
  role: string,
  opts: { districtId?: string; societyIds?: string[] } = {},
) {
  return {
    id,
    username: `${prefix}.${role.toLowerCase()}.${id.slice(0, 6)}`,
    displayName: `Fictional ${role} ${id.slice(0, 4)}`,
    phone: '+94000000000',
    role,
    status: 'ACTIVE',
    passwordHash: passwordHash('test-password-123'),
    districtId: opts.districtId ?? null,
    societyIds: opts.societyIds ?? [],
  };
}
