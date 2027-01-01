/**
 * Skrip alat tiruan pengganti ESP32 untuk menguji API backend di web/.
 *
 * Cara pakai:
 *   npm run mock:device
 *   npm run mock:device -- --reset   (simulasi tahan tombol reset 5 detik)
 *   npm run mock:device -- --once    (kirim 1x readings & poll 1x commands lalu keluar)
 */

const BASE_URL = process.env.API_URL ?? "http://localhost:3000";
const DEVICE_ID = process.env.MOCK_DEVICE_ID ?? "esp32-kolam-teras-01";
const DEVICE_KEY =
  process.env.MOCK_DEVICE_KEY ?? "dev-secret-device-key-min-16-chars";
const PAIRING_CODE = process.env.MOCK_PAIRING_CODE ?? "A1B2C3D4";

const args = new Set(process.argv.slice(2));
const resetPairing = args.has("--reset");
const runOnce = args.has("--once");

// Simpan id perintah yang sudah diproses agar tidak dijalankan dua kali.
const processedCommandIds = new Set<string>();

async function postJson(
  path: string,
  body: unknown,
  headers: Record<string, string> = {}
) {
  const res = await fetch(`${BASE_URL}${path}`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      ...headers,
    },
    body: JSON.stringify(body),
  });
  const data = await res.json();
  return { ok: res.ok, status: res.status, data };
}

async function getJson(path: string, headers: Record<string, string> = {}) {
  const res = await fetch(`${BASE_URL}${path}`, {
    method: "GET",
    headers,
  });
  const data = await res.json();
  return { ok: res.ok, status: res.status, data };
}

const deviceHeaders = {
  "X-Device-Id": DEVICE_ID,
  "X-Device-Key": DEVICE_KEY,
};

async function register() {
  const res = await postJson("/api/device/register", {
    deviceId: DEVICE_ID,
    deviceKey: DEVICE_KEY,
    pairingCode: PAIRING_CODE,
    resetPairing,
  });
  console.log("[REGISTER]", res.status, res.data);
  if (!res.ok) {
    process.exit(1);
  }
  console.log(
    `[PAIRING] Kode pairing aktif (jika belum diklaim): ${PAIRING_CODE}`
  );
}

async function sendReading() {
  const temperatureC = Number((26.8 + Math.random() * 1.4).toFixed(1));
  const turbidityRaw = Math.round(450 + Math.random() * 150);
  const res = await postJson(
    "/api/device/readings",
    {
      temperatureC,
      turbidityRaw,
      waterLevel: "full",
      pumpOn: true,
      filterCleaning: false,
    },
    deviceHeaders
  );
  console.log("[READING]", res.status, res.data);
}

async function pollAndAckCommands() {
  const res = await getJson("/api/device/commands", deviceHeaders);
  if (!res.ok) {
    console.error("[POLL ERROR]", res.status, res.data);
    return;
  }

  const list = (res.data.commands ?? []) as Array<{
    id: string;
    type: string;
    payload: Record<string, unknown>;
    expiresAt: string;
  }>;

  for (const cmd of list) {
    if (processedCommandIds.has(cmd.id)) {
      continue;
    }
    if (new Date(cmd.expiresAt).getTime() <= Date.now()) {
      console.log(`[COMMAND SKIP] ${cmd.id} kedaluwarsa.`);
      continue;
    }

    console.log(`[COMMAND RUN] ${cmd.type} (${cmd.id})`, cmd.payload);
    processedCommandIds.add(cmd.id);

    const ack = await postJson(
      `/api/device/commands/${cmd.id}/ack`,
      {
        status: "acked",
        detail: { executedBy: "mock-esp32", at: new Date().toISOString() },
      },
      deviceHeaders
    );
    console.log("[ACK]", ack.status, ack.data);
  }
}

async function main() {
  await register();
  await sendReading();
  await pollAndAckCommands();

  if (runOnce) {
    return;
  }

  // Sesuai CLAUDE.md: kirim data tiap 30 detik, ambil perintah tiap 5 detik.
  setInterval(sendReading, 30_000);
  setInterval(pollAndAckCommands, 5_000);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
