import assert from "node:assert/strict";
import { randomBytes } from "node:crypto";

/**
 * Tes end-to-end ke server Next.js + TiDB Cloud menggunakan alat tiruan.
 * Pastikan server (`npm run dev`) sudah berjalan dan tabel TiDB sudah dimigrasi.
 *
 * Jalankan:
 *   npm run test:e2e
 */

const BASE_URL = process.env.API_URL ?? "http://localhost:3000";

async function req(
  method: string,
  path: string,
  body?: unknown,
  headers: Record<string, string> = {}
) {
  const res = await fetch(`${BASE_URL}${path}`, {
    method,
    headers: {
      ...(body !== undefined ? { "Content-Type": "application/json" } : {}),
      ...headers,
    },
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });
  const data = (await res.json()) as Record<string, unknown>;
  return { status: res.status, ok: res.ok, data };
}

async function main() {
  const suffix = randomBytes(4).toString("hex");
  const emailA = `e2e-a-${suffix}@example.com`;
  const emailB = `e2e-b-${suffix}@example.com`;
  const password = "PasswordE2E123!";

  const deviceId = `esp32-e2e-${suffix}`;
  const deviceKey = randomBytes(16).toString("hex");
  const pairingCode = randomBytes(4).toString("hex").toUpperCase();

  console.log("1. Daftar User A dan User B...");
  const regA = await req("POST", "/api/auth/register", {
    email: emailA,
    password,
  });
  assert.equal(regA.status, 201, `Register A gagal: ${JSON.stringify(regA.data)}`);
  const tokenA = regA.data.accessToken as string;
  const refreshA = regA.data.refreshToken as string;

  const regB = await req("POST", "/api/auth/register", {
    email: emailB,
    password,
  });
  assert.equal(regB.status, 201, `Register B gagal: ${JSON.stringify(regB.data)}`);
  const tokenB = regB.data.accessToken as string;

  console.log("2. Alat tiruan mendaftar ke /api/device/register...");
  const devReg = await req("POST", "/api/device/register", {
    deviceId,
    deviceKey,
    pairingCode,
  });
  assert.equal(devReg.status, 200, `Device register gagal: ${JSON.stringify(devReg.data)}`);

  console.log("3. User A klaim alat & User B gagal klaim ulang...");
  const claimA = await req(
    "POST",
    "/api/devices/claim",
    { pairingCode, name: "Kolam E2E" },
    { Authorization: `Bearer ${tokenA}` }
  );
  assert.equal(claimA.status, 200, `Claim A gagal: ${JSON.stringify(claimA.data)}`);

  const claimB = await req(
    "POST",
    "/api/devices/claim",
    { pairingCode, name: "Kolam Bajakan" },
    { Authorization: `Bearer ${tokenB}` }
  );
  assert.equal(claimB.status, 404);

  console.log("4. Cek isolasi: User B tidak melihat & tidak bisa perintah alat User A...");
  const listB = await req("GET", "/api/devices", undefined, {
    Authorization: `Bearer ${tokenB}`,
  });
  assert.equal(listB.status, 200);
  assert.equal((listB.data.devices as unknown[]).length, 0);

  const cmdB = await req(
    "POST",
    `/api/devices/${deviceId}/commands`,
    { type: "feed" },
    { Authorization: `Bearer ${tokenB}` }
  );
  assert.equal(cmdB.status, 404);

  console.log("5. Alat tiruan kirim readings...");
  const deviceHeaders = {
    "X-Device-Id": deviceId,
    "X-Device-Key": deviceKey,
  };
  const reading = await req(
    "POST",
    "/api/device/readings",
    {
      temperatureC: 27.5,
      turbidityRaw: 480,
      waterLevel: "full",
      pumpOn: true,
      filterCleaning: false,
    },
    deviceHeaders
  );
  assert.equal(reading.status, 201);

  console.log("6. User A kirim perintah makan -> alat poll & ack...");
  const cmdA = await req(
    "POST",
    `/api/devices/${deviceId}/commands`,
    { type: "feed" },
    { Authorization: `Bearer ${tokenA}` }
  );
  assert.equal(cmdA.status, 201);
  const commandId = (cmdA.data.command as { id: string }).id;

  const polled = await req("GET", "/api/device/commands", undefined, deviceHeaders);
  assert.equal(polled.status, 200);
  assert.equal((polled.data.commands as unknown[]).length, 1);

  const ack = await req(
    "POST",
    `/api/device/commands/${commandId}/ack`,
    { status: "acked", detail: { ok: true } },
    deviceHeaders
  );
  assert.equal(ack.status, 200);

  // Ack kedua harus ditolak (anti dobel)
  const ack2 = await req(
    "POST",
    `/api/device/commands/${commandId}/ack`,
    { status: "acked" },
    deviceHeaders
  );
  assert.equal(ack2.status, 409);

  console.log("7. Logout User A & pastikan refresh token dicabut...");
  const logoutRes = await req("POST", "/api/auth/logout", {
    refreshToken: refreshA,
  });
  assert.equal(logoutRes.status, 200);

  const refreshAfterLogout = await req("POST", "/api/auth/refresh", {
    refreshToken: refreshA,
  });
  assert.equal(refreshAfterLogout.status, 401);

  console.log("SUKSES: Semua skenario end-to-end TiDB + alat tiruan lolos!");
}

main().catch((err) => {
  console.error("GAGAL E2E:", err);
  process.exit(1);
});
