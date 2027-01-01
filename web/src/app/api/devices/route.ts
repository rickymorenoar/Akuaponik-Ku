import { NextRequest, NextResponse } from "next/server";

import { getDb } from "@/db";
import { authenticateUser } from "@/lib/auth";
import { listUserDevicesService } from "@/lib/services/device-service";

export async function GET(request: NextRequest) {
  const auth = await authenticateUser(request);
  if (!auth.ok) return auth.response;

  const db = getDb();
  const items = await listUserDevicesService(db, auth.user.id);
  return NextResponse.json({ devices: items });
}
