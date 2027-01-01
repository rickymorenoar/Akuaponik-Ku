import { readdirSync, readFileSync } from "node:fs";
import path from "node:path";
import { connect } from "@tidbcloud/serverless";

async function main() {
  const url = process.env.DATABASE_URL;
  if (!url) {
    throw new Error("DATABASE_URL belum diatur di web/.env");
  }

  const conn = connect({ url });
  const drizzleDir = path.resolve(process.cwd(), "drizzle");
  const sqlFiles = readdirSync(drizzleDir)
    .filter((f) => f.endsWith(".sql"))
    .sort();

  for (const file of sqlFiles) {
    const raw = readFileSync(path.join(drizzleDir, file), "utf8");
    const statements = raw
      .split("--> statement-breakpoint")
      .map((s) => s.trim())
      .filter(Boolean);

    for (const stmt of statements) {
      try {
        await conn.execute(stmt);
      } catch (err) {
        const msg = err instanceof Error ? err.message.toLowerCase() : "";
        if (
          msg.includes("already exists") ||
          msg.includes("duplicate key name") ||
          msg.includes("duplicate foreign key")
        ) {
          continue;
        }
        throw err;
      }
    }
    console.log(`[MIGRATE] Selesai: ${file}`);
  }

  const ttlPath = path.resolve(process.cwd(), "tidb/ttl.sql");
  const ttlRaw = readFileSync(ttlPath, "utf8");
  const ttlStatements = ttlRaw
    .split(";")
    .map((s) =>
      s
        .split("\n")
        .filter((line) => !line.trim().startsWith("--"))
        .join("\n")
        .trim()
    )
    .filter(Boolean);

  for (const stmt of ttlStatements) {
    await conn.execute(stmt);
  }
  console.log("[TTL] Kebijakan TTL 30 hari aktif untuk readings dan logs.");
}

main().catch((err) => {
  console.error("[MIGRATE ERROR]", err);
  process.exit(1);
});
