import type { AppDb } from "@/db";
import {
  commands,
  devices,
  rateLimits,
  readings,
  refreshTokens,
  settings,
  users,
} from "@/db/schema";

type Row = Record<string, unknown>;

function tableNameOf(table: unknown): string {
  if (table === users) return "users";
  if (table === refreshTokens) return "refresh_tokens";
  if (table === devices) return "devices";
  if (table === readings) return "readings";
  if (table === commands) return "commands";
  if (table === settings) return "settings";
  if (table === rateLimits) return "rate_limits";
  throw new Error("Tabel tidak dikenal pada in-memory db");
}

function getColumnKey(col: { name?: string }): string {
  const map: Record<string, string> = {
    id: "id",
    email: "email",
    password_hash: "passwordHash",
    user_id: "userId",
    token_hash: "tokenHash",
    revoked_at: "revokedAt",
    device_key_hash: "deviceKeyHash",
    pairing_code_hash: "pairingCodeHash",
    owner_id: "ownerId",
    name: "name",
    last_seen_at: "lastSeenAt",
    sleep_until: "sleepUntil",
    created_at: "createdAt",
    updated_at: "updatedAt",
    device_id: "deviceId",
    temperature_c: "temperatureC",
    turbidity_raw: "turbidityRaw",
    water_level: "waterLevel",
    pump_on: "pumpOn",
    filter_cleaning: "filterCleaning",
    recorded_at: "recordedAt",
    type: "type",
    payload: "payload",
    status: "status",
    expires_at: "expiresAt",
    acked_at: "ackedAt",
    ack_detail: "ackDetail",
    temp_warning_c: "tempWarningC",
    temp_danger_c: "tempDangerC",
    turbidity_warning: "turbidityWarning",
    turbidity_danger: "turbidityDanger",
    max_manual_feeds_per_day: "maxManualFeedsPerDay",
    key: "key",
    attempts: "attempts",
    window_start: "windowStart",
    blocked_until: "blockedUntil",
  };
  const sqlName = col.name ?? "";
  return map[sqlName] ?? sqlName;
}

function isStringChunk(c: unknown): c is { value: string[] } {
  return (
    typeof c === "object" &&
    c !== null &&
    "value" in c &&
    Array.isArray((c as { value: unknown }).value) &&
    !("encoder" in c)
  );
}

function isColumnChunk(c: unknown): c is { name: string; table: unknown } {
  return (
    typeof c === "object" &&
    c !== null &&
    "name" in c &&
    "table" in c &&
    !("queryChunks" in c)
  );
}

function isSqlChunk(c: unknown): c is { queryChunks: unknown[] } {
  return typeof c === "object" && c !== null && "queryChunks" in c;
}

function extractParamValue(c: unknown): { found: boolean; value: unknown } {
  if (Array.isArray(c)) {
    const items = c.map((item) => {
      const inner = extractParamValue(item);
      return inner.found ? inner.value : item;
    });
    return { found: true, value: items };
  }
  if (typeof c === "object" && c !== null && "encoder" in c && "value" in c) {
    return { found: true, value: (c as { value: unknown }).value };
  }
  if (c === null || typeof c !== "object" || c instanceof Date) {
    return { found: true, value: c };
  }
  return { found: false, value: undefined };
}

function matchWhere(row: Row, expr: unknown): boolean {
  if (!expr || !isSqlChunk(expr)) return true;
  const chunks = expr.queryChunks;

  const colChunk = chunks.find(isColumnChunk);
  if (!colChunk) {
    const subExprs = chunks.filter(isSqlChunk);
    if (subExprs.length > 0) {
      return subExprs.every((sub) => matchWhere(row, sub));
    }
    return true;
  }

  const key = getColumnKey(colChunk);
  const actual = row[key];

  const opsText = chunks
    .filter(isStringChunk)
    .flatMap((c) => c.value)
    .join(" ")
    .toLowerCase();

  if (opsText.includes("is null")) {
    return actual === null || actual === undefined;
  }
  if (opsText.includes("is not null")) {
    return actual !== null && actual !== undefined;
  }

  const paramValues: unknown[] = [];
  for (const c of chunks) {
    if (c === colChunk || isStringChunk(c)) continue;
    const extracted = extractParamValue(c);
    if (extracted.found) {
      paramValues.push(extracted.value);
    }
  }

  if (opsText.includes(" in ")) {
    const list = paramValues.flatMap((v) => (Array.isArray(v) ? v : [v]));
    return list.includes(actual);
  }

  const target = paramValues[0];
  const left = toComparable(actual, target);
  const right = toComparable(target, actual);
  if (opsText.includes(">=")) {
    return left !== null && right !== null && left >= right;
  }
  if (opsText.includes("<=")) {
    return left !== null && right !== null && left <= right;
  }
  if (opsText.includes(">")) {
    return left !== null && right !== null && left > right;
  }
  if (opsText.includes("=")) {
    return left === right;
  }

  return true;
}

function toComparable(
  v: unknown,
  other?: unknown
): number | string | boolean | null {
  if (v instanceof Date) return v.getTime();
  if (typeof v === "string" && other instanceof Date) {
    const parsed = Date.parse(v);
    if (!Number.isNaN(parsed)) return parsed;
  }
  if (v === undefined || v === null) return null;
  return v as number | string | boolean;
}

export function createInMemoryDb(): AppDb {
  const store: Record<string, Row[]> = {
    users: [],
    refresh_tokens: [],
    devices: [],
    readings: [],
    commands: [],
    settings: [],
    rate_limits: [],
  };
  let readingSeq = 1;

  const db = {
    select() {
      return {
        from(table: unknown) {
          const tName = tableNameOf(table);
          let rows = [...store[tName]];
          const builder = {
            where(expr: unknown) {
              rows = rows.filter((r) => matchWhere(r, expr));
              return builder;
            },
            orderBy() {
              rows = [...rows].sort((a, b) => {
                const ta = (a.recordedAt ?? a.createdAt) as Date | undefined;
                const tb = (b.recordedAt ?? b.createdAt) as Date | undefined;
                return (tb?.getTime() ?? 0) - (ta?.getTime() ?? 0);
              });
              return builder;
            },
            limit(n: number) {
              return Promise.resolve(rows.slice(0, n));
            },
            then<TResult1 = Row[], TResult2 = never>(
              onfulfilled?:
                | ((value: Row[]) => TResult1 | PromiseLike<TResult1>)
                | null,
              onrejected?:
                | ((reason: unknown) => TResult2 | PromiseLike<TResult2>)
                | null
            ) {
              return Promise.resolve(rows).then(onfulfilled, onrejected);
            },
          };
          return builder;
        },
      };
    },
    insert(table: unknown) {
      const tName = tableNameOf(table);
      return {
        values(val: Row) {
          const record: Row = { ...val };
          if (tName === "readings" && record.id === undefined) {
            record.id = readingSeq++;
          }
          if (tName === "settings") {
            record.tempWarningC ??= 30;
            record.tempDangerC ??= 32;
            record.turbidityWarning ??= 40;
            record.turbidityDanger ??= 70;
            record.maxManualFeedsPerDay ??= 3;
          }
          const pkKey =
            tName === "settings"
              ? "deviceId"
              : tName === "rate_limits"
                ? "key"
                : "id";

          const commit = (mode: "insert" | "skip" | "upsert", patch?: Row) => {
            const existing = store[tName].find(
              (r) => r[pkKey] === record[pkKey]
            );
            if (existing) {
              if (mode === "skip") return { rowsAffected: 0 };
              if (mode === "upsert") {
                Object.assign(existing, patch ?? record);
                return { rowsAffected: 1 };
              }
              throw new Error(`Duplicate entry for ${String(record[pkKey])}`);
            }
            if (tName === "users") {
              const dupEmail = store.users.some(
                (u) => u.email === record.email
              );
              if (dupEmail) {
                throw new Error(`Duplicate entry for email`);
              }
            }
            store[tName].push(record);
            return { rowsAffected: 1 };
          };

          return {
            onConflictDoNothing() {
              return Promise.resolve(commit("skip"));
            },
            onDuplicateKeyUpdate(opts: { set: Row }) {
              return Promise.resolve(commit("upsert", opts.set));
            },
            then<TResult1 = { rowsAffected: number }, TResult2 = never>(
              onfulfilled?:
                | ((value: { rowsAffected: number }) =>
                    | TResult1
                    | PromiseLike<TResult1>)
                | null,
              onrejected?:
                | ((reason: unknown) => TResult2 | PromiseLike<TResult2>)
                | null
            ) {
              return Promise.resolve(commit("insert")).then(
                onfulfilled,
                onrejected
              );
            },
          };
        },
      };
    },
    update(table: unknown) {
      const tName = tableNameOf(table);
      return {
        set(patch: Row) {
          let whereExpr: unknown = null;
          const apply = () => {
            let count = 0;
            for (const row of store[tName]) {
              if (matchWhere(row, whereExpr)) {
                Object.assign(row, patch);
                count++;
              }
            }
            return { rowsAffected: count };
          };
          const builder = {
            where(expr: unknown) {
              whereExpr = expr;
              return builder;
            },
            then<TResult1 = { rowsAffected: number }, TResult2 = never>(
              onfulfilled?:
                | ((value: { rowsAffected: number }) =>
                    | TResult1
                    | PromiseLike<TResult1>)
                | null,
              onrejected?:
                | ((reason: unknown) => TResult2 | PromiseLike<TResult2>)
                | null
            ) {
              return Promise.resolve(apply()).then(onfulfilled, onrejected);
            },
          };
          return builder;
        },
      };
    },
  };

  return db as unknown as AppDb;
}
