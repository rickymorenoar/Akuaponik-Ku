import { randomUUID } from "node:crypto";
import { and, eq, isNull } from "drizzle-orm";

import type { AppDb } from "@/db";
import { refreshTokens, users } from "@/db/schema";
import {
  generateRefreshToken,
  getAuthSecret,
  hashPassword,
  hashRefreshToken,
  signAccessToken,
  verifyPassword,
} from "@/lib/crypto";
import { ServiceError } from "./device-service";

const REFRESH_TOKEN_TTL_MS = 30 * 24 * 60 * 60 * 1000; // 30 hari

async function issueSessionTokens(
  db: AppDb,
  user: { id: string; email: string },
  now: Date
) {
  // Pastikan AUTH_SECRET valid sebelum menerbitkan token apa pun.
  getAuthSecret();

  const access = signAccessToken(user, now);
  const rawRefresh = generateRefreshToken();
  const refreshId = randomUUID();
  const refreshExpiresAt = new Date(now.getTime() + REFRESH_TOKEN_TTL_MS);

  await db.insert(refreshTokens).values({
    id: refreshId,
    userId: user.id,
    tokenHash: hashRefreshToken(rawRefresh),
    expiresAt: refreshExpiresAt,
    revokedAt: null,
    createdAt: now,
  });

  return {
    user: { id: user.id, email: user.email },
    accessToken: access.token,
    refreshToken: rawRefresh,
    expiresAt: access.expiresAt,
  };
}

export async function registerUserService(
  db: AppDb,
  input: { email: string; password: string; now?: Date }
) {
  const now = input.now ?? new Date();
  const normalizedEmail = input.email.trim().toLowerCase();

  const existing = await db
    .select()
    .from(users)
    .where(eq(users.email, normalizedEmail))
    .limit(1);

  if (existing.length > 0) {
    throw new ServiceError(
      409,
      "EMAIL_ALREADY_EXISTS",
      "Email ini sudah terdaftar."
    );
  }

  const userId = randomUUID();
  const passwordHash = await hashPassword(input.password);

  try {
    await db.insert(users).values({
      id: userId,
      email: normalizedEmail,
      passwordHash,
      createdAt: now,
    });
  } catch (err) {
    const message = err instanceof Error ? err.message : "";
    if (message.toLowerCase().includes("duplicate")) {
      throw new ServiceError(
        409,
        "EMAIL_ALREADY_EXISTS",
        "Email ini sudah terdaftar."
      );
    }
    throw err;
  }

  return issueSessionTokens(db, { id: userId, email: normalizedEmail }, now);
}

export async function loginUserService(
  db: AppDb,
  input: { email: string; password: string; now?: Date }
) {
  const now = input.now ?? new Date();
  const normalizedEmail = input.email.trim().toLowerCase();

  const rows = await db
    .select()
    .from(users)
    .where(eq(users.email, normalizedEmail))
    .limit(1);

  const user = rows[0];
  if (!user || !(await verifyPassword(input.password, user.passwordHash))) {
    throw new ServiceError(
      401,
      "INVALID_CREDENTIALS",
      "Email atau password salah."
    );
  }

  return issueSessionTokens(db, { id: user.id, email: user.email }, now);
}

export async function refreshSessionService(
  db: AppDb,
  input: { refreshToken: string; now?: Date }
) {
  const now = input.now ?? new Date();
  const tokenHash = hashRefreshToken(input.refreshToken);

  const tokenRows = await db
    .select()
    .from(refreshTokens)
    .where(
      and(
        eq(refreshTokens.tokenHash, tokenHash),
        isNull(refreshTokens.revokedAt)
      )
    )
    .limit(1);

  const tokenRow = tokenRows[0];
  if (!tokenRow || tokenRow.expiresAt.getTime() <= now.getTime()) {
    throw new ServiceError(
      401,
      "INVALID_REFRESH_TOKEN",
      "Sesi tidak dapat diperbarui, silakan masuk ulang."
    );
  }

  const userRows = await db
    .select()
    .from(users)
    .where(eq(users.id, tokenRow.userId))
    .limit(1);

  const user = userRows[0];
  if (!user) {
    throw new ServiceError(401, "INVALID_REFRESH_TOKEN", "Akun tidak ditemukan.");
  }

  // Cabut refresh token lama sebelum menerbitkan yang baru (rotasi token).
  await db
    .update(refreshTokens)
    .set({ revokedAt: now })
    .where(eq(refreshTokens.id, tokenRow.id));

  return issueSessionTokens(db, { id: user.id, email: user.email }, now);
}

export async function logoutUserService(
  db: AppDb,
  input: { refreshToken: string; now?: Date }
) {
  const now = input.now ?? new Date();
  const tokenHash = hashRefreshToken(input.refreshToken);

  await db
    .update(refreshTokens)
    .set({ revokedAt: now })
    .where(
      and(
        eq(refreshTokens.tokenHash, tokenHash),
        isNull(refreshTokens.revokedAt)
      )
    );

  return { loggedOut: true };
}
