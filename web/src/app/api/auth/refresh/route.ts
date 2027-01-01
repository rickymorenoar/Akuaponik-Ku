import { NextRequest, NextResponse } from "next/server";
import { z } from "zod";

import { getDb } from "@/db";
import { errorResponse, zodErrorResponse } from "@/lib/errors";
import { refreshSessionService } from "@/lib/services/auth-service";
import { ServiceError } from "@/lib/services/device-service";

const refreshSchema = z.object({
  refreshToken: z.string().min(1, "Refresh token wajib diisi."),
});

export async function POST(request: NextRequest) {
  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return errorResponse(400, "INVALID_JSON", "Body JSON tidak valid.");
  }

  const parsed = refreshSchema.safeParse(body);
  if (!parsed.success) {
    return zodErrorResponse(parsed.error);
  }

  const db = getDb();
  try {
    const session = await refreshSessionService(db, parsed.data);
    return NextResponse.json(session, { status: 200 });
  } catch (err) {
    if (err instanceof ServiceError) {
      return errorResponse(err.status, err.code, err.message);
    }
    throw err;
  }
}
