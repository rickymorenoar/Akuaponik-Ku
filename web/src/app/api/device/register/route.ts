import { NextRequest, NextResponse } from "next/server";
import { z } from "zod";

import { getDb } from "@/db";
import { errorResponse, zodErrorResponse } from "@/lib/errors";
import { checkAndConsumeRateLimit, getClientIp } from "@/lib/rate-limit";
import { registerDeviceService, ServiceError } from "@/lib/services/device-service";

const registerDeviceSchema = z.object({
  deviceId: z.string().trim().min(4).max(64),
  deviceKey: z.string().trim().min(16).max(128),
  pairingCode: z
    .string()
    .trim()
    .length(8, "Kode pairing harus 8 karakter."),
  resetPairing: z.boolean().optional(),
});

export async function POST(request: NextRequest) {
  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return errorResponse(400, "INVALID_JSON", "Body JSON tidak valid.");
  }

  const parsed = registerDeviceSchema.safeParse(body);
  if (!parsed.success) {
    return zodErrorResponse(parsed.error);
  }

  const db = getDb();
  const ip = getClientIp(request);
  const limit = await checkAndConsumeRateLimit(db, {
    key: `device_register:${ip}`,
    maxAttempts: 15,
    windowMs: 15 * 60 * 1000,
    blockMs: 15 * 60 * 1000,
  });

  if (!limit.allowed) {
    return errorResponse(
      429,
      "RATE_LIMITED",
      `Terlalu banyak percobaan pendaftaran alat. Coba lagi dalam ${limit.retryAfterSec} detik.`
    );
  }

  try {
    const result = await registerDeviceService(db, parsed.data);
    return NextResponse.json(result, { status: 200 });
  } catch (err) {
    if (err instanceof ServiceError) {
      return errorResponse(err.status, err.code, err.message);
    }
    throw err;
  }
}
