import { connect } from "@tidbcloud/serverless";
import { drizzle } from "drizzle-orm/tidb-serverless";

import * as schema from "./schema";

const globalForDb = globalThis as unknown as {
  tidbDb: ReturnType<typeof drizzle<typeof schema>> | undefined;
};

export function getDb() {
  if (!globalForDb.tidbDb) {
    const url = process.env.DATABASE_URL;
    if (!url) {
      throw new Error("DATABASE_URL belum diatur di web/.env");
    }
    const client = connect({ url });
    globalForDb.tidbDb = drizzle({ client, schema });
  }
  return globalForDb.tidbDb;
}

export type AppDb = ReturnType<typeof getDb>;
