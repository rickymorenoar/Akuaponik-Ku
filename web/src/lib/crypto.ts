import { createHash, randomBytes, scryptSync, timingSafeEqual } from "node:crypto";

export function hashDeviceKey(deviceKey: string): string {
  const salt = randomBytes(16).toString("hex");
  const derived = scryptSync(deviceKey, salt, 64).toString("hex");
  return `${salt}:${derived}`;
}

export function verifyDeviceKey(deviceKey: string, storedHash: string): boolean {
  const parts = storedHash.split(":");
  if (parts.length !== 2) return false;
  const [salt, expectedHex] = parts;
  if (!salt || !expectedHex) return false;

  const derived = scryptSync(deviceKey, salt, 64);
  const expected = Buffer.from(expectedHex, "hex");
  if (derived.length !== expected.length) return false;
  return timingSafeEqual(derived, expected);
}

export function hashPairingCode(code: string): string {
  return createHash("sha256")
    .update(code.trim().toUpperCase())
    .digest("hex");
}
