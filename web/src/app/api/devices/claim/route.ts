import { NextRequest, NextResponse } from "next/server";
import { z } from "zod";

import { getDb } from "@/db";
import { authenticateUser } from "@/lib/auth";
import { errorResponse, zodErrorResponse } from "@/lib/errors";
import { checkAndConsumeRateLimit } from "@/lib/rate-limit";
import { claimDeviceService, ServiceError } from "@/lib/services/device-service";

const claimSchema = z.object({
  pairingCode: z
    .string()
    .trim()
    .length(8, "Kode pairing harus 8 karakter."),
  name: z
    .string()
    .trim()
    .min(1, "Nama alat wajib diisi.")
    .max(50, "Nama alat maksimal 50 karakter."),
});

export async function POST(request: NextRequest) {
  const auth = await authenticateUser(request);
  if (!auth.ok) return auth.response;

  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return errorResponse(400, "INVALID_JSON", "Body JSON tidak valid.");
  }

  const parsed = claimSchema.safeParse(body);
  if (!parsed.success) {
    return zodErrorResponse(parsed.error);
  }

  const db = getDb();
  const limit = await checkAndConsumeRateLimit(db, {
    key: `device_claim:${auth.user.id}`,
    maxAttempts: 10,
    windowMs: 15 * 60 * 1000,
    blockMs: 15 * 60 * 1000,
  });

  if (!limit.allowed) {
    return errorResponse(
      429,
      "RATE_LIMITED",
      `Terlalu banyak percobaan klaim alat. Coba lagi dalam ${limit.retryAfterSec} detik.`
    );
  }

  try {
    const device = await claimDeviceService(db, {
      userId: auth.user.id,
      pairingCode: parsed.data.pairingCode,
      name: parsed.data.name,
    });
    return NextResponse.json({ device }, { status: 200 });
  } catch (err) {
    if (err instanceof ServiceError) {
      return errorResponse(err.status, err.code, err.message);
    }
    throw err;
  }
}
