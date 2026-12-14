// The on-device KeyValueStore: one small expo-sqlite table (PRD 11.6, local only).
import { openDatabaseSync } from "expo-sqlite";
import type { KeyValueStore } from "./save";

export const DATABASE_NAME = "retrorugbycup.db";

export function openSqliteStore(): KeyValueStore {
  const db = openDatabaseSync(DATABASE_NAME);
  db.execSync(
    "CREATE TABLE IF NOT EXISTS kv (key TEXT PRIMARY KEY NOT NULL, value TEXT NOT NULL)",
  );
  return {
    get: (key) =>
      db.getFirstSync<{ value: string }>("SELECT value FROM kv WHERE key = ?", [
        key,
      ])?.value ?? null,
    set: (key, value) => {
      db.runSync("INSERT OR REPLACE INTO kv (key, value) VALUES (?, ?)", [
        key,
        value,
      ]);
    },
    remove: (key) => {
      db.runSync("DELETE FROM kv WHERE key = ?", [key]);
    },
  };
}
