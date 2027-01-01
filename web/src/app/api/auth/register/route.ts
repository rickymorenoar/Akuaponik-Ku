import { NextRequest, NextResponse } from "next/server";
import { z } from "zod";

import { getDb } from "@/db";
import { errorResponse, zodErrorResponse } from "@/lib/errors";
import { checkAndConsumeRateLimit, getClientIp } from "@/lib/rate-limit";
import { registerUserService } from "@/lib/services/auth-service";
import { ServiceError } from "@/lib/services/device-service";

const registerSchema = z.object({
  email: z.string().trim().email("Format email tidak valid."),
  password: z
    .string()
    .min(8, "Password minimal 8 karakter.")
    .max(128, "Password terlalu panjang."),
});

export async function POST(request: NextRequest) {
  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return errorResponse(400, "INVALID_JSON", "Body JSON tidak valid.");
  }

  const parsed = registerSchema.safeParse(body);
  if (!parsed.success) {
    return zodErrorResponse(parsed.error);
  }

  const db = getDb();
  const ip = getClientIp(request);
  const limit = await checkAndConsumeRateLimit(db, {
    key: `auth_register:${ip}`,
    maxAttempts: 5,
    windowMs: 15 * 60 * 1000,
    blockMs: 15 * 60 * 1000,
  });

  if (!limit.allowed) {
    return errorResponse(
      429,
      "RATE_LIMITED",
      `Terlalu banyak percobaan daftar. Coba lagi dalam ${limit.retryAfterSec} detik.`
    );
  }

  try {
    const session = await registerUserService(db, parsed.data);
    return NextResponse.json(session, { status: 201 });
  } catch (err) {
    if (err instanceof ServiceError) {
      return errorResponse(err.status, err.code, err.message);
    }
    throw err;
  }
}
