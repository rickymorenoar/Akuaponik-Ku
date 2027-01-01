import {
  boolean,
  doublePrecision,
  index,
  integer,
  jsonb,
  pgTable,
  serial,
  text,
  timestamp,
  uuid,
} from "drizzle-orm/pg-core";

export const devices = pgTable("devices", {
  id: text("id").primaryKey(),
  deviceKeyHash: text("device_key_hash").notNull(),
  pairingCodeHash: text("pairing_code_hash"),
  ownerId: uuid("owner_id"),
  name: text("name"),
  lastSeenAt: timestamp("last_seen_at", { withTimezone: true }),
  sleepUntil: timestamp("sleep_until", { withTimezone: true }),
  createdAt: timestamp("created_at", { withTimezone: true })
    .defaultNow()
    .notNull(),
  updatedAt: timestamp("updated_at", { withTimezone: true })
    .defaultNow()
    .notNull(),
});

export const readings = pgTable(
  "readings",
  {
    id: serial("id").primaryKey(),
    deviceId: text("device_id")
      .notNull()
      .references(() => devices.id, { onDelete: "cascade" }),
    temperatureC: doublePrecision("temperature_c").notNull(),
    turbidityRaw: doublePrecision("turbidity_raw").notNull(),
    waterLevel: text("water_level").notNull(),
    pumpOn: boolean("pump_on").notNull(),
    filterCleaning: boolean("filter_cleaning").notNull(),
    recordedAt: timestamp("recorded_at", { withTimezone: true })
      .defaultNow()
      .notNull(),
  },
  (table) => [
    index("readings_device_recorded_idx").on(table.deviceId, table.recordedAt),
  ]
);

export const commands = pgTable(
  "commands",
  {
    id: uuid("id").primaryKey(),
    deviceId: text("device_id")
      .notNull()
      .references(() => devices.id, { onDelete: "cascade" }),
    type: text("type").notNull(),
    payload: jsonb("payload")
      .$type<Record<string, unknown>>()
      .default({})
      .notNull(),
    status: text("status").default("pending").notNull(),
    expiresAt: timestamp("expires_at", { withTimezone: true }).notNull(),
    ackedAt: timestamp("acked_at", { withTimezone: true }),
    ackDetail: jsonb("ack_detail").$type<Record<string, unknown>>(),
    createdAt: timestamp("created_at", { withTimezone: true })
      .defaultNow()
      .notNull(),
  },
  (table) => [
    index("commands_device_status_idx").on(table.deviceId, table.status),
  ]
);

export const schedules = pgTable("schedules", {
  id: uuid("id").defaultRandom().primaryKey(),
  deviceId: text("device_id")
    .notNull()
    .references(() => devices.id, { onDelete: "cascade" }),
  hour: integer("hour").notNull(),
  minute: integer("minute").notNull(),
  portions: integer("portions").default(1).notNull(),
  enabled: boolean("enabled").default(true).notNull(),
  createdAt: timestamp("created_at", { withTimezone: true })
    .defaultNow()
    .notNull(),
});

export const settings = pgTable("settings", {
  deviceId: text("device_id")
    .primaryKey()
    .references(() => devices.id, { onDelete: "cascade" }),
  tempWarningC: doublePrecision("temp_warning_c").default(30).notNull(),
  tempDangerC: doublePrecision("temp_danger_c").default(32).notNull(),
  turbidityWarning: doublePrecision("turbidity_warning").default(40).notNull(),
  turbidityDanger: doublePrecision("turbidity_danger").default(70).notNull(),
  maxManualFeedsPerDay: integer("max_manual_feeds_per_day")
    .default(3)
    .notNull(),
  updatedAt: timestamp("updated_at", { withTimezone: true })
    .defaultNow()
    .notNull(),
});

export const logs = pgTable(
  "logs",
  {
    id: text("id").primaryKey(),
    deviceId: text("device_id")
      .notNull()
      .references(() => devices.id, { onDelete: "cascade" }),
    level: text("level").notNull(),
    code: text("code").notNull(),
    message: text("message").notNull(),
    createdAt: timestamp("created_at", { withTimezone: true })
      .defaultNow()
      .notNull(),
  },
  (table) => [index("logs_device_created_idx").on(table.deviceId, table.createdAt)]
);

export const rateLimits = pgTable("rate_limits", {
  key: text("key").primaryKey(),
  attempts: integer("attempts").default(1).notNull(),
  windowStart: timestamp("window_start", { withTimezone: true })
    .defaultNow()
    .notNull(),
  blockedUntil: timestamp("blocked_until", { withTimezone: true }),
});
