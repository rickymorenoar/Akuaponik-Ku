import { randomUUID } from "node:crypto";
import { and, desc, eq, gte, gt, inArray, isNull, lte } from "drizzle-orm";

import type { AppDb } from "@/db";
import { commands, devices, readings, settings } from "@/db/schema";
import {
  hashDeviceKey,
  hashPairingCode,
  verifyDeviceKey,
} from "@/lib/crypto";

export class ServiceError extends Error {
  constructor(
    public readonly status: number,
    public readonly code: string,
    message: string
  ) {
    super(message);
  }
}

function extractAffectedRows(result: unknown): number {
  if (typeof result === "object" && result !== null) {
    const r = result as { rowsAffected?: number; affectedRows?: number };
    if (typeof r.rowsAffected === "number") return r.rowsAffected;
    if (typeof r.affectedRows === "number") return r.affectedRows;
  }
  if (Array.isArray(result) && result.length > 0) {
    return extractAffectedRows(result[0]);
  }
  return 0;
}

export async function registerDeviceService(
  db: AppDb,
  input: {
    deviceId: string;
    deviceKey: string;
    pairingCode: string;
    resetPairing?: boolean;
    now?: Date;
  }
) {
  const now = input.now ?? new Date();
  const existing = await db
    .select()
    .from(devices)
    .where(eq(devices.id, input.deviceId))
    .limit(1);

  const row = existing[0];
  if (!row) {
    await db.insert(devices).values({
      id: input.deviceId,
      deviceKeyHash: hashDeviceKey(input.deviceKey),
      pairingCodeHash: hashPairingCode(input.pairingCode),
      ownerId: null,
      name: null,
      lastSeenAt: now,
      createdAt: now,
      updatedAt: now,
    });

    await db
      .insert(settings)
      .values({
        deviceId: input.deviceId,
        updatedAt: now,
      })
      .onDuplicateKeyUpdate({ set: { updatedAt: now } });

    return {
      deviceId: input.deviceId,
      claimed: false,
      ownershipReset: false,
    };
  }

  if (!verifyDeviceKey(input.deviceKey, row.deviceKeyHash)) {
    throw new ServiceError(
      403,
      "DEVICE_KEY_MISMATCH",
      "Perangkat sudah terdaftar dengan kunci berbeda."
    );
  }

  if (input.resetPairing) {
    // Kepemilikan lama hanya dilepas jika ada tanda reset dari tombol fisik.
    await db
      .update(devices)
      .set({
        ownerId: null,
        name: null,
        pairingCodeHash: hashPairingCode(input.pairingCode),
        lastSeenAt: now,
        updatedAt: now,
      })
      .where(eq(devices.id, row.id));

    return {
      deviceId: row.id,
      claimed: false,
      ownershipReset: true,
    };
  }

  await db
    .update(devices)
    .set({
      lastSeenAt: now,
      updatedAt: now,
    })
    .where(eq(devices.id, row.id));

  return {
    deviceId: row.id,
    claimed: row.ownerId !== null,
    ownershipReset: false,
  };
}

export async function claimDeviceService(
  db: AppDb,
  input: {
    userId: string;
    pairingCode: string;
    name: string;
    now?: Date;
  }
) {
  const now = input.now ?? new Date();
  const codeHash = hashPairingCode(input.pairingCode);

  const rows = await db
    .select()
    .from(devices)
    .where(eq(devices.pairingCodeHash, codeHash))
    .limit(1);

  const device = rows[0];
  if (!device) {
    throw new ServiceError(
      404,
      "PAIRING_CODE_INVALID",
      "Kode pairing tidak ditemukan atau sudah dipakai."
    );
  }

  // Klaim secara atomik: pastikan ownerId masih NULL dan pairingCodeHash masih cocok.
  const updateRes = await db
    .update(devices)
    .set({
      ownerId: input.userId,
      name: input.name.trim(),
      pairingCodeHash: null,
      updatedAt: now,
    })
    .where(
      and(
        eq(devices.id, device.id),
        isNull(devices.ownerId),
        eq(devices.pairingCodeHash, codeHash)
      )
    );

  if (extractAffectedRows(updateRes) !== 1) {
    throw new ServiceError(
      409,
      "DEVICE_ALREADY_CLAIMED",
      "Alat ini sudah dimiliki akun lain."
    );
  }

  const updatedRows = await db
    .select()
    .from(devices)
    .where(and(eq(devices.id, device.id), eq(devices.ownerId, input.userId)))
    .limit(1);

  const updated = updatedRows[0];
  return {
    id: updated?.id ?? device.id,
    name: updated?.name ?? input.name.trim(),
    lastSeenAt: updated?.lastSeenAt?.toISOString() ?? null,
  };
}

export async function listUserDevicesService(
  db: AppDb,
  userId: string,
  now: Date = new Date()
) {
  // Tidak ada RLS di TiDB: wajib menyaring berdasarkan ownerId.
  const ownedDevices = await db
    .select()
    .from(devices)
    .where(eq(devices.ownerId, userId));

  const offlineCutoffMs = 2 * 60 * 1000;
  const result = [];

  for (const device of ownedDevices) {
    const latestRows = await db
      .select()
      .from(readings)
      .where(eq(readings.deviceId, device.id))
      .orderBy(desc(readings.recordedAt))
      .limit(1);

    const latest = latestRows[0] ?? null;
    const isOnline =
      device.lastSeenAt !== null &&
      now.getTime() - device.lastSeenAt.getTime() <= offlineCutoffMs;

    result.push({
      id: device.id,
      name: device.name ?? device.id,
      online: isOnline,
      lastSeenAt: device.lastSeenAt?.toISOString() ?? null,
      sleepUntil: device.sleepUntil?.toISOString() ?? null,
      latestReading: latest
        ? {
            temperatureC: latest.temperatureC,
            turbidityRaw: latest.turbidityRaw,
            waterLevel: latest.waterLevel,
            pumpOn: latest.pumpOn,
            filterCleaning: latest.filterCleaning,
            recordedAt: latest.recordedAt.toISOString(),
          }
        : null,
    });
  }

  return result;
}

export async function recordReadingService(
  db: AppDb,
  input: {
    deviceId: string;
    temperatureC: number;
    turbidityRaw: number;
    waterLevel: "full" | "empty";
    pumpOn: boolean;
    filterCleaning: boolean;
    recordedAt?: Date;
    now?: Date;
  }
) {
  const now = input.now ?? new Date();
  const recordedAt = input.recordedAt ?? now;

  await db.insert(readings).values({
    deviceId: input.deviceId,
    temperatureC: input.temperatureC,
    turbidityRaw: input.turbidityRaw,
    waterLevel: input.waterLevel,
    pumpOn: input.pumpOn,
    filterCleaning: input.filterCleaning,
    recordedAt,
  });

  await db
    .update(devices)
    .set({
      lastSeenAt: now,
      updatedAt: now,
    })
    .where(eq(devices.id, input.deviceId));

  return {
    deviceId: input.deviceId,
    recordedAt: recordedAt.toISOString(),
  };
}

function getStartOfWibDayUtc(now: Date): Date {
  const wibOffsetMs = 7 * 60 * 60 * 1000;
  const wibNow = new Date(now.getTime() + wibOffsetMs);
  const startOfWibDay = Date.UTC(
    wibNow.getUTCFullYear(),
    wibNow.getUTCMonth(),
    wibNow.getUTCDate(),
    0,
    0,
    0,
    0
  );
  return new Date(startOfWibDay - wibOffsetMs);
}

export async function createDeviceCommandService(
  db: AppDb,
  input: {
    userId: string;
    deviceId: string;
    type: "feed" | "pump" | "clean_filter" | "sleep";
    payload?: Record<string, unknown>;
    ttlSeconds?: number;
    now?: Date;
  }
) {
  const now = input.now ?? new Date();
  const deviceRows = await db
    .select()
    .from(devices)
    .where(
      and(eq(devices.id, input.deviceId), eq(devices.ownerId, input.userId))
    )
    .limit(1);

  const device = deviceRows[0];
  if (!device) {
    throw new ServiceError(
      404,
      "DEVICE_NOT_FOUND",
      "Alat tidak ditemukan atau bukan milik akun ini."
    );
  }

  if (input.type === "feed") {
    const pendingFeeds = await db
      .select()
      .from(commands)
      .where(
        and(
          eq(commands.deviceId, device.id),
          eq(commands.type, "feed"),
          eq(commands.status, "pending"),
          gt(commands.expiresAt, now)
        )
      )
      .limit(1);

    if (pendingFeeds.length > 0) {
      throw new ServiceError(
        409,
        "FEED_ALREADY_PENDING",
        "Perintah beri makan sebelumnya masih menunggu alat."
      );
    }

    const settingRows = await db
      .select()
      .from(settings)
      .where(eq(settings.deviceId, device.id))
      .limit(1);
    const maxManual = settingRows[0]?.maxManualFeedsPerDay ?? 3;

    const startOfDay = getStartOfWibDayUtc(now);
    const todayFeeds = await db
      .select()
      .from(commands)
      .where(
        and(
          eq(commands.deviceId, device.id),
          eq(commands.type, "feed"),
          inArray(commands.status, ["pending", "acked"]),
          gte(commands.createdAt, startOfDay)
        )
      );

    if (todayFeeds.length >= maxManual) {
      throw new ServiceError(
        429,
        "DAILY_FEED_LIMIT",
        `Batas beri makan manual harian (${maxManual} kali) sudah tercapai.`
      );
    }
  }

  const commandId = randomUUID();
  const ttlMs = (input.ttlSeconds ?? 120) * 1000;
  const expiresAt = new Date(now.getTime() + ttlMs);
  const payload = input.payload ?? {};

  await db.insert(commands).values({
    id: commandId,
    deviceId: device.id,
    type: input.type,
    payload,
    status: "pending",
    expiresAt,
    createdAt: now,
  });

  return {
    id: commandId,
    deviceId: device.id,
    type: input.type,
    payload,
    status: "pending",
    expiresAt: expiresAt.toISOString(),
    createdAt: now.toISOString(),
  };
}

export async function pollDeviceCommandsService(
  db: AppDb,
  deviceId: string,
  now: Date = new Date()
) {
  await db
    .update(devices)
    .set({ lastSeenAt: now, updatedAt: now })
    .where(eq(devices.id, deviceId));

  // Tandai perintah kedaluwarsa agar tidak pernah dikirim lagi.
  await db
    .update(commands)
    .set({ status: "expired" })
    .where(
      and(
        eq(commands.deviceId, deviceId),
        eq(commands.status, "pending"),
        lte(commands.expiresAt, now)
      )
    );

  const active = await db
    .select()
    .from(commands)
    .where(
      and(
        eq(commands.deviceId, deviceId),
        eq(commands.status, "pending"),
        gt(commands.expiresAt, now)
      )
    )
    .orderBy(commands.createdAt);

  return active.map((c) => ({
    id: c.id,
    type: c.type,
    payload: c.payload,
    expiresAt: c.expiresAt.toISOString(),
  }));
}

export async function ackDeviceCommandService(
  db: AppDb,
  input: {
    deviceId: string;
    commandId: string;
    status: "acked" | "failed";
    detail?: Record<string, unknown>;
    now?: Date;
  }
) {
  const now = input.now ?? new Date();
  const rows = await db
    .select()
    .from(commands)
    .where(
      and(
        eq(commands.id, input.commandId),
        eq(commands.deviceId, input.deviceId)
      )
    )
    .limit(1);

  const cmd = rows[0];
  if (!cmd) {
    throw new ServiceError(
      404,
      "COMMAND_NOT_FOUND",
      "Perintah tidak ditemukan."
    );
  }

  if (cmd.status === "acked" || cmd.status === "failed") {
    throw new ServiceError(
      409,
      "COMMAND_ALREADY_ACKED",
      "Perintah sudah pernah diproses, tidak boleh dijalankan dua kali."
    );
  }

  if (cmd.expiresAt.getTime() <= now.getTime()) {
    await db
      .update(commands)
      .set({ status: "expired" })
      .where(eq(commands.id, cmd.id));
    throw new ServiceError(
      410,
      "COMMAND_EXPIRED",
      "Perintah sudah kedaluwarsa."
    );
  }

  await db
    .update(commands)
    .set({
      status: input.status,
      ackedAt: now,
      ackDetail: input.detail ?? null,
    })
    .where(eq(commands.id, cmd.id));

  return {
    id: cmd.id,
    status: input.status,
    ackedAt: now.toISOString(),
  };
}
