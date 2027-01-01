import { NextRequest, NextResponse } from "next/server";
import { z } from "zod";

import { getDb } from "@/db";
import { authenticateDevice } from "@/lib/auth";
import { errorResponse, zodErrorResponse } from "@/lib/errors";
import { recordReadingService } from "@/lib/services/device-service";

const readingSchema = z.object({
  temperatureC: z.number().min(-10).max(80),
  turbidityRaw: z.number().min(0).max(4095),
  waterLevel: z.enum(["full", "empty"]),
  pumpOn: z.boolean(),
  filterCleaning: z.boolean(),
  recordedAt: z.string().datetime().optional(),
});

export async function POST(request: NextRequest) {
  const db = getDb();
  const auth = await authenticateDevice(request, db);
  if (!auth.ok) return auth.response;

  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return errorResponse(400, "INVALID_JSON", "Body JSON tidak valid.");
  }

  const parsed = readingSchema.safeParse(body);
  if (!parsed.success) {
    return zodErrorResponse(parsed.error);
  }

  const result = await recordReadingService(db, {
    deviceId: auth.device.id,
    temperatureC: parsed.data.temperatureC,
    turbidityRaw: parsed.data.turbidityRaw,
    waterLevel: parsed.data.waterLevel,
    pumpOn: parsed.data.pumpOn,
    filterCleaning: parsed.data.filterCleaning,
    recordedAt: parsed.data.recordedAt
      ? new Date(parsed.data.recordedAt)
      : undefined,
  });

  return NextResponse.json({ reading: result }, { status: 201 });
}
