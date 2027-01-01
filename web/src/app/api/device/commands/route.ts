import { NextRequest, NextResponse } from "next/server";

import { getDb } from "@/db";
import { authenticateDevice } from "@/lib/auth";
import { pollDeviceCommandsService } from "@/lib/services/device-service";

export async function GET(request: NextRequest) {
  const db = getDb();
  const auth = await authenticateDevice(request, db);
  if (!auth.ok) return auth.response;

  const items = await pollDeviceCommandsService(db, auth.device.id);
  return NextResponse.json({ commands: items });
}
