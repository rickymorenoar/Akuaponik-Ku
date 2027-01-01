import { drizzle } from "drizzle-orm/postgres-js";
import postgres from "postgres";

import * as schema from "./schema";

const globalForDb = globalThis as unknown as {
  postgresClient: ReturnType<typeof postgres> | undefined;
};

function createClient() {
  const url = process.env.DATABASE_URL;
  if (!url) {
    throw new Error("DATABASE_URL belum diatur di web/.env");
  }
  // Supabase Transaction Pooler (port 6543) tidak mendukung prepared statements.
  return postgres(url, { prepare: false });
}

export function getDb() {
  if (!globalForDb.postgresClient) {
    globalForDb.postgresClient = createClient();
  }
  return drizzle(globalForDb.postgresClient, { schema });
}

export type AppDb = ReturnType<typeof getDb>;
