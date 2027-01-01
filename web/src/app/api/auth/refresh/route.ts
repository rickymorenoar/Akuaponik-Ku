import { NextRequest, NextResponse } from "next/server";
import { z } from "zod";

import { errorResponse, zodErrorResponse } from "@/lib/errors";
import { createSupabaseAuthClient } from "@/lib/supabase";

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

  const supabase = createSupabaseAuthClient();
  const { data, error } = await supabase.auth.refreshSession({
    refresh_token: parsed.data.refreshToken,
  });

  if (error || !data.session || !data.user) {
    return errorResponse(
      401,
      "INVALID_REFRESH_TOKEN",
      "Sesi tidak dapat diperbarui, silakan masuk ulang."
    );
  }

  return NextResponse.json({
    user: { id: data.user.id, email: data.user.email ?? null },
    accessToken: data.session.access_token,
    refreshToken: data.session.refresh_token,
    expiresAt: data.session.expires_at ?? null,
  });
}
