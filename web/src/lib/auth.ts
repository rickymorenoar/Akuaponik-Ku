import { eq } from "drizzle-orm";
import type { NextRequest } from "next/server";

import type { AppDb } from "@/db";
import { devices } from "@/db/schema";
import { verifyDeviceKey } from "./crypto";
import { errorResponse } from "./errors";
import { createSupabaseAuthClient } from "./supabase";

export interface AuthenticatedUser {
  id: string;
  email: string | null;
}

export async function authenticateUser(request: NextRequest): Promise<
  | { ok: true; user: AuthenticatedUser }
  | { ok: false; response: ReturnType<typeof errorResponse> }
> {
  const header = request.headers.get("authorization");
  if (!header || !header.startsWith("Bearer ")) {
    return {
      ok: false,
      response: errorResponse(
        401,
        "UNAUTHORIZED",
        "Token login tidak ditemukan."
      ),
    };
  }

  const token = header.slice("Bearer ".length).trim();
  if (!token) {
    return {
      ok: false,
      response: errorResponse(401, "UNAUTHORIZED", "Token login kosong."),
    };
  }

  const supabase = createSupabaseAuthClient();
  const { data, error } = await supabase.auth.getUser(token);
  if (error || !data.user) {
    return {
      ok: false,
      response: errorResponse(
        401,
        "INVALID_TOKEN",
        "Sesi tidak valid atau sudah berakhir."
      ),
    };
  }

  return {
    ok: true,
    user: {
      id: data.user.id,
      email: data.user.email ?? null,
    },
  };
}

export async function authenticateDevice(
  request: NextRequest,
  db: AppDb
): Promise<
  | { ok: true; device: typeof devices.$inferSelect }
  | { ok: false; response: ReturnType<typeof errorResponse> }
> {
  const deviceId = request.headers.get("x-device-id")?.trim();
  const deviceKey = request.headers.get("x-device-key")?.trim();

  if (!deviceId || !deviceKey) {
    return {
      ok: false,
      response: errorResponse(
        401,
        "DEVICE_UNAUTHORIZED",
        "Header X-Device-Id dan X-Device-Key wajib diisi."
      ),
    };
  }

  const rows = await db
    .select()
    .from(devices)
    .where(eq(devices.id, deviceId))
    .limit(1);

  const device = rows[0];
  if (!device || !verifyDeviceKey(deviceKey, device.deviceKeyHash)) {
    return {
      ok: false,
      response: errorResponse(
        401,
        "DEVICE_INVALID_KEY",
        "Identitas atau kunci alat tidak valid."
      ),
    };
  }

  return { ok: true, device };
}
