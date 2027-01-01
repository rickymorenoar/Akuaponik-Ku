import { NextRequest, NextResponse } from "next/server";
import { z } from "zod";

import { getDb } from "@/db";
import { errorResponse, zodErrorResponse } from "@/lib/errors";
import { logoutUserService } from "@/lib/services/auth-service";

const logoutSchema = z.object({
  refreshToken: z.string().min(1, "Refresh token wajib diisi."),
});

export async function POST(request: NextRequest) {
  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return errorResponse(400, "INVALID_JSON", "Body JSON tidak valid.");
  }

  const parsed = logoutSchema.safeParse(body);
  if (!parsed.success) {
    return zodErrorResponse(parsed.error);
  }

  const db = getDb();
  const result = await logoutUserService(db, parsed.data);
  return NextResponse.json(result, { status: 200 });
}
