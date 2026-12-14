import fs from "node:fs";
import path from "node:path";
import type { MatchConfig, MatchResult } from "../types/bridge";
import {
  MATCH_HISTORY_LIMIT,
  addToHistory,
  aggregatePlayers,
  buildMatchRecord,
  emptyStats,
  leaders,
  matchSummary,
  tryScorers,
  type MatchRecord,
} from "./stats";

const root = path.resolve(__dirname, "../../..");
const config: MatchConfig = JSON.parse(
  fs.readFileSync(
    path.join(root, "godot/data/dev/sample_match_config.json"),
    "utf8",
  ),
);
// A real Godot match.full_time (scripts/tools/export_match_result_fixture.gd).
const godotResult: MatchResult = JSON.parse(
  fs.readFileSync(
    path.join(root, "schema/fixtures/match_full_time.json"),
    "utf8",
  ),
).payload;

function record(
  id: string,
  result: MatchResult,
  tournamentId?: string,
): MatchRecord {
  return buildMatchRecord(config, result, {
    id,
    playedAt: "2026-12-13T10:00:00Z",
    tournamentId,
  });
}

function resultWith(
  stats: Record<string, Partial<ReturnType<typeof emptyStats>>>,
): MatchResult {
  const playerStats: MatchResult["playerStats"] = {};
  for (const [id, partial] of Object.entries(stats)) {
    playerStats[id] = { ...emptyStats(), ...partial };
  }
  return { ...godotResult, playerStats };
}

test("a record names every player of both squads from the match config", () => {
  const entry = record("m1", godotResult);
  expect(Object.keys(entry.players)).toHaveLength(46);
  expect(entry.players["home-10"].teamName).toBe(config.home.name);
  expect(entry.players["away-b1"].team).toBe("away");
  expect(entry.homeName).toBe(config.home.name);
});

test("history keeps the newest 20 matches and replaces a repeated id", () => {
  let history: MatchRecord[] = [];
  for (let index = 0; index < MATCH_HISTORY_LIMIT + 5; index += 1) {
    history = addToHistory(history, record(`m${index}`, godotResult));
  }
  expect(history).toHaveLength(MATCH_HISTORY_LIMIT);
  expect(history[0].id).toBe(`m${MATCH_HISTORY_LIMIT + 4}`);
  history = addToHistory(
    history,
    record(`m${MATCH_HISTORY_LIMIT + 4}`, godotResult),
  );
  expect(history).toHaveLength(MATCH_HISTORY_LIMIT);
});

test("cumulative stats add up across matches and only count players who played", () => {
  const first = record(
    "m1",
    resultWith({
      "home-12": { tries: 2, metersGained: 31.4, minutesPlayed: 80 },
      "home-b1": {},
    }),
  );
  const second = record(
    "m2",
    resultWith({
      "home-12": { tries: 1, metersGained: 10.2, minutesPlayed: 40 },
      "away-6": { tacklesMade: 9, minutesPlayed: 80 },
    }),
  );
  const totals = aggregatePlayers([first, second]);
  expect(totals["home-12"]).toMatchObject({
    tries: 3,
    metersGained: 41.6,
    matches: 2,
    minutesPlayed: 120,
  });
  expect(totals["away-6"]).toMatchObject({ tacklesMade: 9, matches: 1 });
  expect(totals["home-b1"]).toBeUndefined();
});

test("tournament totals use only that tournament's matches", () => {
  const worldCup = record(
    "wc1",
    resultWith({ "home-12": { tries: 2, minutesPlayed: 80 } }),
    "wc-2026",
  );
  const friendly = record(
    "ex1",
    resultWith({ "home-12": { tries: 5, minutesPlayed: 80 } }),
  );
  expect(
    aggregatePlayers([worldCup, friendly], "wc-2026")["home-12"].tries,
  ).toBe(2);
  expect(aggregatePlayers([worldCup, friendly])["home-12"].tries).toBe(7);
});

test("leaders: tries, tackles and metres, highest first, no zeros", () => {
  const totals = aggregatePlayers([
    record(
      "m1",
      resultWith({
        "home-12": { tries: 2, metersGained: 40, minutesPlayed: 80 },
        "home-14": { tries: 3, metersGained: 55, minutesPlayed: 80 },
        "away-7": { tacklesMade: 12, minutesPlayed: 80 },
      }),
    ),
  ]);
  expect(leaders(totals, "tries").map((entry) => entry.id)).toEqual([
    "home-14",
    "home-12",
  ]);
  expect(leaders(totals, "tacklesMade").map((entry) => entry.id)).toEqual([
    "away-7",
  ]);
  expect(leaders(totals, "metersGained", 1)[0].id).toBe("home-14");
});

test("a real Godot result: summary rows, scorers and totals agree with the score", () => {
  const entry = record("godot", godotResult);
  const rows = matchSummary(entry);
  expect(rows[0]).toEqual({
    label: "Score",
    home: `${godotResult.home.points}`,
    away: `${godotResult.away.points}`,
  });
  expect(rows.map((row) => row.label)).toContain("Ruck retention");
  const scorerTries = tryScorers(entry).reduce(
    (sum, scorer) => sum + scorer.tries,
    0,
  );
  expect(scorerTries).toBe(godotResult.home.tries + godotResult.away.tries);
  const totals = aggregatePlayers([entry]);
  const homeMeters = Object.values(totals)
    .filter((player) => player.teamName === config.home.name)
    .reduce((sum, player) => sum + player.metersGained, 0);
  expect(homeMeters).toBeCloseTo(
    godotResult.teamStats.home.totalMetersGained,
    0,
  );
});
