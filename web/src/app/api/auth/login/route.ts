import { NextRequest, NextResponse } from "next/server";
import { z } from "zod";

import { getDb } from "@/db";
import { errorResponse, zodErrorResponse } from "@/lib/errors";
import { checkAndConsumeRateLimit, getClientIp } from "@/lib/rate-limit";
import { loginUserService } from "@/lib/services/auth-service";
import { ServiceError } from "@/lib/services/device-service";

const loginSchema = z.object({
  email: z.string().trim().email("Format email tidak valid."),
  password: z.string().min(1, "Password wajib diisi."),
});

export async function POST(request: NextRequest) {
  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return errorResponse(400, "INVALID_JSON", "Body JSON tidak valid.");
  }

  const parsed = loginSchema.safeParse(body);
  if (!parsed.success) {
    return zodErrorResponse(parsed.error);
  }

  const db = getDb();
  const ip = getClientIp(request);
  const limit = await checkAndConsumeRateLimit(db, {
    key: `auth_login:${ip}`,
    maxAttempts: 10,
    windowMs: 15 * 60 * 1000,
    blockMs: 15 * 60 * 1000,
  });

  if (!limit.allowed) {
    return errorResponse(
      429,
      "RATE_LIMITED",
      `Terlalu banyak percobaan masuk. Coba lagi dalam ${limit.retryAfterSec} detik.`
    );
  }

  try {
    const session = await loginUserService(db, parsed.data);
    return NextResponse.json(session, { status: 200 });
  } catch (err) {
    if (err instanceof ServiceError) {
      return errorResponse(err.status, err.code, err.message);
    }
    throw err;
  }
}
