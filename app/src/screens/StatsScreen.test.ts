import fs from "node:fs";
import path from "node:path";
import type { MatchConfig, MatchResult } from "../types/bridge";
import { buildMatchRecord } from "../state/stats";
import { LEADER_COUNT, statsScreenModel } from "./StatsScreen";

const root = path.resolve(__dirname, "../../..");
const config: MatchConfig = JSON.parse(
  fs.readFileSync(
    path.join(root, "godot/data/dev/sample_match_config.json"),
    "utf8",
  ),
);
const result: MatchResult = JSON.parse(
  fs.readFileSync(
    path.join(root, "schema/fixtures/match_full_time.json"),
    "utf8",
  ),
).payload;

const record = (id: string, tournamentId?: string) =>
  buildMatchRecord(config, result, {
    id,
    playedAt: "2026-12-13T10:00:00Z",
    tournamentId,
  });

test("the Stats screen shows tries, tackles and metres leaders", () => {
  const model = statsScreenModel([record("m2"), record("m1")]);
  expect(model.matches.map((match) => match.id)).toEqual(["m2", "m1"]);
  expect(model.tables.map((table) => table.title)).toEqual([
    "TRIES",
    "TACKLES",
    "METRES",
  ]);
  for (const table of model.tables) {
    expect(table.rows.length).toBeLessThanOrEqual(LEADER_COUNT);
  }
  expect(model.tables[1].rows.length).toBeGreaterThan(0);
});

test("a tournament view lists only that tournament's matches", () => {
  const model = statsScreenModel([record("wc1", "wc"), record("ex1")], "wc");
  expect(model.matches.map((match) => match.id)).toEqual(["wc1"]);
});
