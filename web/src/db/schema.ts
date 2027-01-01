import {
  bigint,
  boolean,
  datetime,
  double,
  index,
  int,
  json,
  mysqlTable,
  uniqueIndex,
  varchar,
} from "drizzle-orm/mysql-core";

export const users = mysqlTable(
  "users",
  {
    id: varchar("id", { length: 36 }).primaryKey(),
    email: varchar("email", { length: 255 }).notNull(),
    passwordHash: varchar("password_hash", { length: 255 }).notNull(),
    createdAt: datetime("created_at", { mode: "date", fsp: 3 }).notNull(),
  },
  (table) => [uniqueIndex("users_email_idx").on(table.email)]
);

export const refreshTokens = mysqlTable(
  "refresh_tokens",
  {
    id: varchar("id", { length: 36 }).primaryKey(),
    userId: varchar("user_id", { length: 36 })
      .notNull()
      .references(() => users.id, { onDelete: "cascade" }),
    tokenHash: varchar("token_hash", { length: 64 }).notNull(),
    expiresAt: datetime("expires_at", { mode: "date", fsp: 3 }).notNull(),
    revokedAt: datetime("revoked_at", { mode: "date", fsp: 3 }),
    createdAt: datetime("created_at", { mode: "date", fsp: 3 }).notNull(),
  },
  (table) => [
    uniqueIndex("refresh_tokens_hash_idx").on(table.tokenHash),
    index("refresh_tokens_user_idx").on(table.userId),
  ]
);

export const devices = mysqlTable(
  "devices",
  {
    id: varchar("id", { length: 64 }).primaryKey(),
    deviceKeyHash: varchar("device_key_hash", { length: 255 }).notNull(),
    pairingCodeHash: varchar("pairing_code_hash", { length: 64 }),
    ownerId: varchar("owner_id", { length: 36 }).references(() => users.id, {
      onDelete: "set null",
    }),
    name: varchar("name", { length: 100 }),
    lastSeenAt: datetime("last_seen_at", { mode: "date", fsp: 3 }),
    sleepUntil: datetime("sleep_until", { mode: "date", fsp: 3 }),
    createdAt: datetime("created_at", { mode: "date", fsp: 3 }).notNull(),
    updatedAt: datetime("updated_at", { mode: "date", fsp: 3 }).notNull(),
  },
  (table) => [
    index("devices_owner_idx").on(table.ownerId),
    index("devices_pairing_hash_idx").on(table.pairingCodeHash),
  ]
);

export const readings = mysqlTable(
  "readings",
  {
    id: bigint("id", { mode: "number", unsigned: true })
      .autoincrement()
      .primaryKey(),
    deviceId: varchar("device_id", { length: 64 })
      .notNull()
      .references(() => devices.id, { onDelete: "cascade" }),
    temperatureC: double("temperature_c").notNull(),
    turbidityRaw: double("turbidity_raw").notNull(),
    waterLevel: varchar("water_level", { length: 16 }).notNull(),
    pumpOn: boolean("pump_on").notNull(),
    filterCleaning: boolean("filter_cleaning").notNull(),
    recordedAt: datetime("recorded_at", { mode: "date", fsp: 3 }).notNull(),
  },
  (table) => [
    index("readings_device_recorded_idx").on(table.deviceId, table.recordedAt),
  ]
);

export const commands = mysqlTable(
  "commands",
  {
    id: varchar("id", { length: 36 }).primaryKey(),
    deviceId: varchar("device_id", { length: 64 })
      .notNull()
      .references(() => devices.id, { onDelete: "cascade" }),
    type: varchar("type", { length: 32 }).notNull(),
    payload: json("payload").$type<Record<string, unknown>>().notNull(),
    status: varchar("status", { length: 16 }).notNull(),
    expiresAt: datetime("expires_at", { mode: "date", fsp: 3 }).notNull(),
    ackedAt: datetime("acked_at", { mode: "date", fsp: 3 }),
    ackDetail: json("ack_detail").$type<Record<string, unknown> | null>(),
    createdAt: datetime("created_at", { mode: "date", fsp: 3 }).notNull(),
  },
  (table) => [
    index("commands_device_status_idx").on(table.deviceId, table.status),
  ]
);

export const schedules = mysqlTable("schedules", {
  id: varchar("id", { length: 36 }).primaryKey(),
  deviceId: varchar("device_id", { length: 64 })
    .notNull()
    .references(() => devices.id, { onDelete: "cascade" }),
  hour: int("hour").notNull(),
  minute: int("minute").notNull(),
  portions: int("portions").default(1).notNull(),
  enabled: boolean("enabled").default(true).notNull(),
  createdAt: datetime("created_at", { mode: "date", fsp: 3 }).notNull(),
});

export const settings = mysqlTable("settings", {
  deviceId: varchar("device_id", { length: 64 })
    .primaryKey()
    .references(() => devices.id, { onDelete: "cascade" }),
  tempWarningC: double("temp_warning_c").default(30).notNull(),
  tempDangerC: double("temp_danger_c").default(32).notNull(),
  turbidityWarning: double("turbidity_warning").default(40).notNull(),
  turbidityDanger: double("turbidity_danger").default(70).notNull(),
  maxManualFeedsPerDay: int("max_manual_feeds_per_day").default(3).notNull(),
  updatedAt: datetime("updated_at", { mode: "date", fsp: 3 }).notNull(),
});

export const logs = mysqlTable(
  "logs",
  {
    id: varchar("id", { length: 64 }).primaryKey(),
    deviceId: varchar("device_id", { length: 64 })
      .notNull()
      .references(() => devices.id, { onDelete: "cascade" }),
    level: varchar("level", { length: 16 }).notNull(),
    code: varchar("code", { length: 64 }).notNull(),
    message: varchar("message", { length: 500 }).notNull(),
    createdAt: datetime("created_at", { mode: "date", fsp: 3 }).notNull(),
  },
  (table) => [
    index("logs_device_created_idx").on(table.deviceId, table.createdAt),
  ]
);

export const rateLimits = mysqlTable("rate_limits", {
  key: varchar("key", { length: 128 }).primaryKey(),
  attempts: int("attempts").default(1).notNull(),
  windowStart: datetime("window_start", { mode: "date", fsp: 3 }).notNull(),
  blockedUntil: datetime("blocked_until", { mode: "date", fsp: 3 }),
});
