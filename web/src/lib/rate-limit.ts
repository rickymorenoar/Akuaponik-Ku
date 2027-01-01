import { eq } from "drizzle-orm";
import type { NextRequest } from "next/server";

import type { AppDb } from "@/db";
import { rateLimits } from "@/db/schema";

export interface RateLimitOptions {
  key: string;
  maxAttempts: number;
  windowMs: number;
  blockMs: number;
  now?: Date;
}

export interface RateLimitResult {
  allowed: boolean;
  retryAfterSec: number;
}

/**
 * Rate limit berbasis database PostgreSQL agar tetap konsisten lintas
 * instance serverless/restart.
 */
export async function checkAndConsumeRateLimit(
  db: AppDb,
  opts: RateLimitOptions
): Promise<RateLimitResult> {
  const now = opts.now ?? new Date();
  const existing = await db
    .select()
    .from(rateLimits)
    .where(eq(rateLimits.key, opts.key))
    .limit(1);

  const row = existing[0];
  if (!row) {
    await db
      .insert(rateLimits)
      .values({
        key: opts.key,
        attempts: 1,
        windowStart: now,
        blockedUntil: null,
      })
      .onDuplicateKeyUpdate({ set: { key: opts.key } });
    return { allowed: true, retryAfterSec: 0 };
  }

  if (row.blockedUntil && row.blockedUntil.getTime() > now.getTime()) {
    const retryAfterSec = Math.ceil(
      (row.blockedUntil.getTime() - now.getTime()) / 1000
    );
    return { allowed: false, retryAfterSec };
  }

  const windowExpired =
    now.getTime() - row.windowStart.getTime() >= opts.windowMs;
  if (windowExpired) {
    await db
      .update(rateLimits)
      .set({
        attempts: 1,
        windowStart: now,
        blockedUntil: null,
      })
      .where(eq(rateLimits.key, opts.key));
    return { allowed: true, retryAfterSec: 0 };
  }

  const nextAttempts = row.attempts + 1;
  if (nextAttempts > opts.maxAttempts) {
    const blockedUntil = new Date(now.getTime() + opts.blockMs);
    await db
      .update(rateLimits)
      .set({
        attempts: nextAttempts,
        blockedUntil,
      })
      .where(eq(rateLimits.key, opts.key));
    return {
      allowed: false,
      retryAfterSec: Math.ceil(opts.blockMs / 1000),
    };
  }

  await db
    .update(rateLimits)
    .set({ attempts: nextAttempts })
    .where(eq(rateLimits.key, opts.key));
  return { allowed: true, retryAfterSec: 0 };
}

export function getClientIp(request: NextRequest): string {
  const forwarded = request.headers.get("x-forwarded-for");
  if (forwarded) {
    const first = forwarded.split(",")[0]?.trim();
    if (first) return first;
  }
  return request.headers.get("x-real-ip")?.trim() || "unknown";
}
