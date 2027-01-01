import { NextRequest, NextResponse } from "next/server";
import { z } from "zod";

import { getDb } from "@/db";
import { authenticateUser } from "@/lib/auth";
import { errorResponse, zodErrorResponse } from "@/lib/errors";
import {
  createDeviceCommandService,
  ServiceError,
} from "@/lib/services/device-service";

const commandSchema = z.object({
  type: z.enum(["feed", "pump", "clean_filter", "sleep"]),
  payload: z.record(z.string(), z.unknown()).optional(),
  ttlSeconds: z.number().int().min(30).max(600).optional(),
});

export async function POST(
  request: NextRequest,
  context: { params: Promise<{ deviceId: string }> }
) {
  const auth = await authenticateUser(request);
  if (!auth.ok) return auth.response;

  const { deviceId } = await context.params;

  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return errorResponse(400, "INVALID_JSON", "Body JSON tidak valid.");
  }

  const parsed = commandSchema.safeParse(body);
  if (!parsed.success) {
    return zodErrorResponse(parsed.error);
  }

  const db = getDb();
  try {
    const command = await createDeviceCommandService(db, {
      userId: auth.user.id,
      deviceId,
      type: parsed.data.type,
      payload: parsed.data.payload,
      ttlSeconds: parsed.data.ttlSeconds,
    });
    return NextResponse.json({ command }, { status: 201 });
  } catch (err) {
    if (err instanceof ServiceError) {
      return errorResponse(err.status, err.code, err.message);
    }
    throw err;
  }
}
