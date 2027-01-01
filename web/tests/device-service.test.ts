import { beforeAll, describe, expect, it } from "vitest";

import { getAuthSecret, verifyAccessToken } from "@/lib/crypto";
import { checkAndConsumeRateLimit } from "@/lib/rate-limit";
import {
  loginUserService,
  logoutUserService,
  refreshSessionService,
  registerUserService,
} from "@/lib/services/auth-service";
import {
  ackDeviceCommandService,
  claimDeviceService,
  createDeviceCommandService,
  listUserDevicesService,
  pollDeviceCommandsService,
  recordReadingService,
  registerDeviceService,
  ServiceError,
} from "@/lib/services/device-service";
import { createInMemoryDb } from "./in-memory-db";

describe("Backend Akuaponik Ku (TiDB + Auth)", () => {
  beforeAll(() => {
    process.env.AUTH_SECRET =
      "test-secret-key-minimal-32-characters-long-12345";
  });

  it("Menolak jalan jika AUTH_SECRET kosong atau kurang dari 32 karakter", () => {
    const prev = process.env.AUTH_SECRET;
    process.env.AUTH_SECRET = "terlalu-pendek";
    expect(() => getAuthSecret()).toThrow(/32 karakter/);
    process.env.AUTH_SECRET = "";
    expect(() => getAuthSecret()).toThrow(/32 karakter/);
    process.env.AUTH_SECRET = prev;
  });

  it("Daftar, login, refresh token, dan logout mencabut refresh token", async () => {
    const db = createInMemoryDb();

    const registered = await registerUserService(db, {
      email: "UserA@example.com",
      password: "PasswordAman123",
    });
    expect(registered.user.email).toBe("usera@example.com");
    expect(verifyAccessToken(registered.accessToken)?.sub).toBe(
      registered.user.id
    );

    // Email duplikat ditolak
    await expect(
      registerUserService(db, {
        email: "usera@example.com",
        password: "PasswordLain123",
      })
    ).rejects.toMatchObject({ status: 409, code: "EMAIL_ALREADY_EXISTS" });

    // Login dengan password salah ditolak
    await expect(
      loginUserService(db, {
        email: "usera@example.com",
        password: "SalahPassword",
      })
    ).rejects.toMatchObject({ status: 401, code: "INVALID_CREDENTIALS" });

    // Login berhasil
    const loggedIn = await loginUserService(db, {
      email: "usera@example.com",
      password: "PasswordAman123",
    });

    // Refresh token memutar token lama
    const refreshed = await refreshSessionService(db, {
      refreshToken: loggedIn.refreshToken,
    });
    expect(refreshed.refreshToken).not.toBe(loggedIn.refreshToken);

    // Token lama yang sudah dirotasi ditolak
    await expect(
      refreshSessionService(db, {
        refreshToken: loggedIn.refreshToken,
      })
    ).rejects.toMatchObject({ status: 401, code: "INVALID_REFRESH_TOKEN" });

    // Logout mencabut refresh token aktif
    await logoutUserService(db, { refreshToken: refreshed.refreshToken });
    await expect(
      refreshSessionService(db, {
        refreshToken: refreshed.refreshToken,
      })
    ).rejects.toMatchObject({ status: 401, code: "INVALID_REFRESH_TOKEN" });
  });

  it("User A tidak bisa melihat atau mengirim perintah ke alat User B", async () => {
    const db = createInMemoryDb();
    const userA = await registerUserService(db, {
      email: "usera@example.com",
      password: "PasswordA123",
    });
    const userB = await registerUserService(db, {
      email: "userb@example.com",
      password: "PasswordB123",
    });

    await registerDeviceService(db, {
      deviceId: "esp32-user-b",
      deviceKey: "secret-key-user-b-123456",
      pairingCode: "BBBB1111",
    });

    await claimDeviceService(db, {
      userId: userB.user.id,
      pairingCode: "BBBB1111",
      name: "Kolam User B",
    });

    const listA = await listUserDevicesService(db, userA.user.id);
    expect(listA).toHaveLength(0);

    const listB = await listUserDevicesService(db, userB.user.id);
    expect(listB).toHaveLength(1);
    expect(listB[0].name).toBe("Kolam User B");

    await expect(
      createDeviceCommandService(db, {
        userId: userA.user.id,
        deviceId: "esp32-user-b",
        type: "feed",
      })
    ).rejects.toMatchObject({
      status: 404,
      code: "DEVICE_NOT_FOUND",
    });
  });

  it("Klaim alat atomik & kepemilikan hanya dilepas saat tanda reset tombol dikirim", async () => {
    const db = createInMemoryDb();
    const userA = "11111111-1111-4111-8111-111111111111";
    const userB = "22222222-2222-4222-8222-222222222222";
    const key = "secret-key-esp32-0001";

    await registerDeviceService(db, {
      deviceId: "esp32-01",
      deviceKey: key,
      pairingCode: "CODE0001",
    });

    // Simulasi dua akun mencoba mengklaim kode pairing yang sama bersamaan
    const results = await Promise.allSettled([
      claimDeviceService(db, {
        userId: userA,
        pairingCode: "CODE0001",
        name: "Kolam Teras",
      }),
      claimDeviceService(db, {
        userId: userB,
        pairingCode: "CODE0001",
        name: "Kolam B",
      }),
    ]);

    const fulfilled = results.filter((r) => r.status === "fulfilled");
    const rejected = results.filter((r) => r.status === "rejected");
    expect(fulfilled).toHaveLength(1);
    expect(rejected).toHaveLength(1);

    // Restart biasa tanpa tanda reset -> kepemilikan tetap User A
    const restartRes = await registerDeviceService(db, {
      deviceId: "esp32-01",
      deviceKey: key,
      pairingCode: "CODE0002",
      resetPairing: false,
    });
    expect(restartRes.claimed).toBe(true);
    expect(restartRes.ownershipReset).toBe(false);
    expect(await listUserDevicesService(db, userA)).toHaveLength(1);

    // Key berbeda ditolak
    await expect(
      registerDeviceService(db, {
        deviceId: "esp32-01",
        deviceKey: "wrong-key-1234567890",
        pairingCode: "CODE0003",
        resetPairing: true,
      })
    ).rejects.toMatchObject({ status: 403, code: "DEVICE_KEY_MISMATCH" });

    // Tanda reset tombol fisik + key sama -> kepemilikan lama dilepas
    const resetRes = await registerDeviceService(db, {
      deviceId: "esp32-01",
      deviceKey: key,
      pairingCode: "CODE9999",
      resetPairing: true,
    });
    expect(resetRes.ownershipReset).toBe(true);
    expect(await listUserDevicesService(db, userA)).toHaveLength(0);

    await claimDeviceService(db, {
      userId: userB,
      pairingCode: "CODE9999",
      name: "Kolam Baru",
    });
    expect(await listUserDevicesService(db, userB)).toHaveLength(1);
  });

  it("Perintah makan yang sama tidak dijalankan dua kali dan menghormati batas harian", async () => {
    const db = createInMemoryDb();
    const userA = "11111111-1111-4111-8111-111111111111";
    const now = new Date("2027-01-01T05:00:00.000Z");

    await registerDeviceService(db, {
      deviceId: "esp32-feed",
      deviceKey: "secret-key-feed-123456",
      pairingCode: "FEED1111",
      now,
    });
    await claimDeviceService(db, {
      userId: userA,
      pairingCode: "FEED1111",
      name: "Kolam Pakan",
      now,
    });

    const cmd1 = await createDeviceCommandService(db, {
      userId: userA,
      deviceId: "esp32-feed",
      type: "feed",
      now,
    });

    await expect(
      createDeviceCommandService(db, {
        userId: userA,
        deviceId: "esp32-feed",
        type: "feed",
        now,
      })
    ).rejects.toMatchObject({ status: 409, code: "FEED_ALREADY_PENDING" });

    const polled = await pollDeviceCommandsService(db, "esp32-feed", now);
    expect(polled).toHaveLength(1);
    expect(polled[0].id).toBe(cmd1.id);

    await ackDeviceCommandService(db, {
      deviceId: "esp32-feed",
      commandId: cmd1.id,
      status: "acked",
      now,
    });

    await expect(
      ackDeviceCommandService(db, {
        deviceId: "esp32-feed",
        commandId: cmd1.id,
        status: "acked",
        now,
      })
    ).rejects.toMatchObject({ status: 409, code: "COMMAND_ALREADY_ACKED" });

    expect(await pollDeviceCommandsService(db, "esp32-feed", now)).toHaveLength(
      0
    );

    const cmd2 = await createDeviceCommandService(db, {
      userId: userA,
      deviceId: "esp32-feed",
      type: "feed",
      now,
    });
    await ackDeviceCommandService(db, {
      deviceId: "esp32-feed",
      commandId: cmd2.id,
      status: "acked",
      now,
    });

    const cmd3 = await createDeviceCommandService(db, {
      userId: userA,
      deviceId: "esp32-feed",
      type: "feed",
      now,
    });
    await ackDeviceCommandService(db, {
      deviceId: "esp32-feed",
      commandId: cmd3.id,
      status: "acked",
      now,
    });

    await expect(
      createDeviceCommandService(db, {
        userId: userA,
        deviceId: "esp32-feed",
        type: "feed",
        now,
      })
    ).rejects.toBeInstanceOf(ServiceError);
  });

  it("Data sensor masuk dan status offline terdeteksi setelah 2 menit", async () => {
    const db = createInMemoryDb();
    const userA = "11111111-1111-4111-8111-111111111111";
    const t0 = new Date("2027-01-01T05:00:00.000Z");

    await registerDeviceService(db, {
      deviceId: "esp32-sensor",
      deviceKey: "secret-key-sensor-1234",
      pairingCode: "SENS1111",
      now: t0,
    });
    await claimDeviceService(db, {
      userId: userA,
      pairingCode: "SENS1111",
      name: "Kolam Sensor",
      now: t0,
    });

    await recordReadingService(db, {
      deviceId: "esp32-sensor",
      temperatureC: 27.6,
      turbidityRaw: 510,
      waterLevel: "full",
      pumpOn: true,
      filterCleaning: false,
      now: t0,
    });

    const onlineList = await listUserDevicesService(
      db,
      userA,
      new Date(t0.getTime() + 60_000)
    );
    expect(onlineList[0].online).toBe(true);
    expect(onlineList[0].latestReading?.temperatureC).toBe(27.6);

    const offlineList = await listUserDevicesService(
      db,
      userA,
      new Date(t0.getTime() + 130_000)
    );
    expect(offlineList[0].online).toBe(false);
  });

  it("Rate limit disimpan di database dan memblokir percobaan berlebih", async () => {
    const db = createInMemoryDb();
    const now = new Date("2027-01-01T05:00:00.000Z");

    for (let i = 0; i < 3; i++) {
      const res = await checkAndConsumeRateLimit(db, {
        key: "auth_login:127.0.0.1",
        maxAttempts: 3,
        windowMs: 60_000,
        blockMs: 120_000,
        now,
      });
      expect(res.allowed).toBe(true);
    }

    const blocked = await checkAndConsumeRateLimit(db, {
      key: "auth_login:127.0.0.1",
      maxAttempts: 3,
      windowMs: 60_000,
      blockMs: 120_000,
      now,
    });
    expect(blocked.allowed).toBe(false);
    expect(blocked.retryAfterSec).toBe(120);
  });
});
