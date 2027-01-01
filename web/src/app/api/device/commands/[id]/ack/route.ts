import { NextRequest, NextResponse } from "next/server";
import { z } from "zod";

import { getDb } from "@/db";
import { authenticateDevice } from "@/lib/auth";
import { errorResponse, zodErrorResponse } from "@/lib/errors";
import {
  ackDeviceCommandService,
  ServiceError,
} from "@/lib/services/device-service";

const ackSchema = z.object({
  status: z.enum(["acked", "failed"]),
  detail: z.record(z.string(), z.unknown()).optional(),
});

export async function POST(
  request: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  const db = getDb();
  const auth = await authenticateDevice(request, db);
  if (!auth.ok) return auth.response;

  const { id } = await context.params;

  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return errorResponse(400, "INVALID_JSON", "Body JSON tidak valid.");
  }

  const parsed = ackSchema.safeParse(body);
  if (!parsed.success) {
    return zodErrorResponse(parsed.error);
  }

  try {
    const command = await ackDeviceCommandService(db, {
      deviceId: auth.device.id,
      commandId: id,
      status: parsed.data.status,
      detail: parsed.data.detail,
    });
    return NextResponse.json({ command });
  } catch (err) {
    if (err instanceof ServiceError) {
      return errorResponse(err.status, err.code, err.message);
    }
    throw err;
  }
}
