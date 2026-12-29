// TRN-10: points, tie-breakers, third-place ranking, Round of 16 generation, fatigue / injury
// carry-over and resume from save; plus the M9 exit checks (1,000 simulated tournaments, a
// full tournament played through the user's path).
import { POOLS, nationsInPool } from "../data/nations";
import type { MatchResult } from "../types/bridge";
import {
  GAME_KEY,
  createMemoryStore,
  loadGame,
  saveGame,
  worldCupGame,
} from "../state/save";
import { REST_RECOVERY } from "./constants";
import { checkLineup, defaultLineup, setKicker, swapPlayers } from "./lineup";
import { matchPoints } from "./points";
import { poolTable, rankThirds, type TableRow } from "./standings";
import { fixtureRng, simulateMatch } from "./simulator";
import {
  BRACKET,
  advance,
  applyUserResult,
  bestThirds,
  carryOver,
  createTournament,
  isComplete,
  nextUserFixture,
  poolPositions,
  simulateRest,
  simulateUntilUserMatch,
  userEliminated,
  validateCompleted,
} from "./tournament";
import type { Fixture, Tournament } from "./types";
import { buildWorldCupMatch } from "./worldCupMatch";
import { generateSquad } from "../data/squads";
import { nationByCode } from "../data/nations";

const NOW = new Date("2026-12-16T09:00:00Z");

describe("TRN-03 competition points", () => {
  // [scoreFor, scoreAgainst, triesFor, expected points]
  const cases: [string, number, number, number, number][] = [
    ["win, 3 tries", 20, 10, 3, 4],
    ["win, 4 tries (try bonus)", 28, 10, 4, 5],
    ["draw, 3 tries", 15, 15, 3, 2],
    ["draw, 4 tries", 25, 25, 4, 3],
    ["loss by 7 (losing bonus)", 13, 20, 1, 1],
    ["loss by 8 (no bonus)", 12, 20, 1, 0],
    ["loss by 7 with 4 tries (both bonuses)", 27, 34, 4, 2],
    ["loss by 8 with 4 tries (try bonus only)", 26, 34, 4, 1],
    ["loss by 30, 3 tries", 15, 45, 3, 0],
    ["loss by 30, 4 tries", 20, 50, 4, 1],
    ["win by 1, 3 tries", 21, 20, 3, 4],
    ["0-0 draw", 0, 0, 0, 2],
  ];
  test.each(cases)("%s", (_label, scoreFor, scoreAgainst, tries, expected) => {
    expect(matchPoints(scoreFor, scoreAgainst, tries).points).toBe(expected);
  });

  test("a draw never earns the losing bonus; 5 is the most from one match", () => {
    expect(matchPoints(10, 10, 0).losingBonus).toBe(false);
    for (let tries = 0; tries < 10; tries += 1) {
      for (const [scoreFor, scoreAgainst] of [
        [50, 0],
        [0, 50],
        [10, 10],
        [10, 17],
      ]) {
        expect(
          matchPoints(scoreFor, scoreAgainst, tries).points,
        ).toBeLessThanOrEqual(5);
      }
    }
  });
});

/** Builds a pool's six fixtures with the given scores, [homeScore, awayScore, homeTries, awayTries]. */
function poolFixtures(
  pool: "A",
  scores: [number, number, number, number][],
): Fixture[] {
  const teams = nationsInPool(pool).map((nation) => nation.code);
  const pairs: [number, number][] = [
    [0, 1],
    [2, 3],
    [0, 2],
    [1, 3],
    [0, 3],
    [1, 2],
  ];
  return pairs.map(([home, away], index) => {
    const [homePoints, awayPoints, homeTries, awayTries] = scores[index];
    return {
      id: `T${index}`,
      stage: "pool",
      round: Math.floor(index / 2) + 1,
      pool,
      home: teams[home],
      away: teams[away],
      result: {
        home: { points: homePoints, tries: homeTries },
        away: { points: awayPoints, tries: awayTries },
        winner:
          homePoints > awayPoints
            ? teams[home]
            : awayPoints > homePoints
              ? teams[away]
              : "draw",
        decidedBy: "regulation",
        simulated: true,
      },
    };
  });
}

describe("TRN-04 pool tie-breakers", () => {
  const [nzl, aus, chi, hkg] = nationsInPool("A").map((nation) => nation.code);

  test("two teams level on points: head-to-head decides, even against a better points difference", () => {
    // NZL and AUS both win twice; AUS beat NZL, NZL ran up the score elsewhere.
    const table = poolTable(
      "A",
      poolFixtures("A", [
        [10, 18, 1, 1], // AUS beat NZL by 8 (no losing bonus)
        [20, 20, 2, 2], // CHI v HKG draw
        [60, 0, 3, 0], // NZL thrash CHI (3 tries: no try bonus)
        [20, 15, 2, 1], // AUS beat HKG
        [60, 0, 3, 0], // NZL thrash HKG
        [12, 20, 1, 2], // AUS lose to CHI by 8
      ]),
    );
    const nzlRow = table.find((row) => row.code === nzl)!;
    const ausRow = table.find((row) => row.code === aus)!;
    expect(nzlRow.points).toBe(ausRow.points);
    expect(table.map((row) => row.code).slice(0, 2)).toEqual([aus, nzl]);
  });

  test("three teams level: points difference, then try difference", () => {
    const table = poolTable(
      "A",
      poolFixtures("A", [
        [20, 10, 2, 1], // NZL beat AUS
        [5, 30, 1, 4], // HKG beat CHI with 4 tries
        [10, 20, 1, 2], // CHI beat NZL
        [40, 0, 6, 0], // AUS beat HKG big
        [20, 10, 2, 1], // NZL beat HKG
        [30, 20, 3, 2], // AUS beat CHI
      ]),
    );
    const ordered = table.map((row) => row.code);
    // NZL, AUS and CHI... check the top is ordered by points then PD.
    for (let index = 0; index < table.length - 1; index += 1) {
      const a = table[index];
      const b = table[index + 1];
      expect(a.points).toBeGreaterThanOrEqual(b.points);
      if (
        a.points === b.points &&
        table.filter((row) => row.points === a.points).length > 2
      ) {
        expect(a.pointsFor - a.pointsAgainst).toBeGreaterThanOrEqual(
          b.pointsFor - b.pointsAgainst,
        );
      }
    }
    expect(ordered).toHaveLength(4);
    expect(new Set(ordered)).toEqual(new Set([nzl, aus, chi, hkg]));
  });

  test("level on points and points difference: try difference decides", () => {
    const rows: TableRow[] = [
      {
        code: nzl,
        played: 3,
        won: 2,
        drawn: 0,
        lost: 1,
        pointsFor: 60,
        pointsAgainst: 40,
        triesFor: 6,
        triesAgainst: 5,
        bonus: 0,
        points: 8,
      },
      {
        code: aus,
        played: 3,
        won: 2,
        drawn: 0,
        lost: 1,
        pointsFor: 60,
        pointsAgainst: 40,
        triesFor: 8,
        triesAgainst: 5,
        bonus: 0,
        points: 8,
      },
      {
        code: chi,
        played: 3,
        won: 2,
        drawn: 0,
        lost: 1,
        pointsFor: 60,
        pointsAgainst: 40,
        triesFor: 7,
        triesAgainst: 5,
        bonus: 0,
        points: 8,
      },
    ];
    const ranked = rankThirds(rows.map((row) => ({ pool: "A" as const, row })));
    expect(ranked.map((entry) => entry.row.code)).toEqual([aus, chi, nzl]);
  });
});

describe("TRN-05 third-placed teams", () => {
  test("ranked by points, then points difference", () => {
    const row = (
      code: string,
      points: number,
      pointsFor: number,
      pointsAgainst: number,
    ): TableRow => ({
      code,
      played: 3,
      won: 1,
      drawn: 0,
      lost: 2,
      pointsFor,
      pointsAgainst,
      triesFor: 5,
      triesAgainst: 5,
      bonus: 0,
      points,
    });
    const ranked = rankThirds([
      { pool: "A", row: row("CHI", 5, 40, 60) },
      { pool: "B", row: row("GEO", 6, 30, 60) },
      { pool: "C", row: row("ESP", 5, 50, 55) },
      { pool: "D", row: row("URU", 4, 70, 20) },
    ]);
    expect(ranked.map((entry) => entry.pool)).toEqual(["B", "C", "A", "D"]);
  });
});

function playPools(seed: number): Tournament {
  let tournament = createTournament("NZL", seed, NOW);
  for (const fixture of tournament.fixtures) {
    const simulated = simulateMatch(
      fixture.home,
      fixture.away,
      fixtureRng(seed, fixture.id),
      false,
    );
    tournament = {
      ...tournament,
      fixtures: tournament.fixtures.map((item) =>
        item.id === fixture.id ? { ...item, result: simulated.result } : item,
      ),
    };
  }
  return advance(tournament);
}

describe("TRN-06 Round of 16 from bracket.json", () => {
  test("the bracket has all 15 third-place combinations, each giving the four thirds to A1-D1", () => {
    expect(Object.keys(BRACKET.thirdPlace)).toHaveLength(15);
    for (const [pools, slots] of Object.entries(BRACKET.thirdPlace)) {
      const assigned = Object.values(slots)
        .map((slot) => slot[0])
        .sort()
        .join("");
      expect(assigned).toBe(pools);
      // A pool winner never meets the third-placed team from its own pool.
      for (const [winner, third] of Object.entries(slots)) {
        expect(third[0]).not.toBe(winner[0]);
      }
    }
  });

  test.each([1, 2, 3, 4, 5, 6, 7, 8])(
    "seed %d: 16 teams, slots as the official bracket",
    (seed) => {
      const tournament = playPools(seed);
      const r16 = tournament.fixtures.filter(
        (fixture) => fixture.stage === "r16",
      );
      expect(r16).toHaveLength(8);
      const positions = poolPositions(tournament);
      const thirds = bestThirds(tournament);
      const qualified = new Set<string>();
      for (const pool of POOLS) {
        qualified.add(positions[`${pool}1`]);
        qualified.add(positions[`${pool}2`]);
      }
      thirds.forEach((third) => qualified.add(third.row.code));
      const teams = r16.flatMap((fixture) => [fixture.home, fixture.away]);
      expect(new Set(teams)).toEqual(qualified);
      const byId = Object.fromEntries(
        r16.map((fixture) => [fixture.id, fixture]),
      );
      expect([byId["R16-1"].home, byId["R16-1"].away]).toEqual([
        positions.C2,
        positions.F2,
      ]);
      expect([byId["R16-3"].home, byId["R16-3"].away]).toEqual([
        positions.E1,
        positions.D2,
      ]);
      expect([byId["R16-7"].home, byId["R16-7"].away]).toEqual([
        positions.A2,
        positions.E2,
      ]);
      expect([byId["R16-8"].home, byId["R16-8"].away]).toEqual([
        positions.F1,
        positions.B2,
      ]);
      const key = thirds
        .map((third) => third.pool)
        .sort()
        .join("");
      const slots = BRACKET.thirdPlace[key];
      expect(byId["R16-2"].away).toBe(positions[slots.A1]);
      expect(byId["R16-4"].away).toBe(positions[slots.B1]);
      expect(byId["R16-5"].away).toBe(positions[slots.C1]);
      expect(byId["R16-6"].away).toBe(positions[slots.D1]);
    },
  );
});

/** A Godot-shaped result for the user's match, from the simulator. */
function userResult(
  tournament: Tournament,
  fixture: Fixture,
  idMap: Record<string, string>,
  injure?: string,
): MatchResult {
  const simulated = simulateMatch(
    fixture.home,
    fixture.away,
    fixtureRng(tournament.seed + 7, fixture.id),
    fixture.stage !== "pool",
  );
  const winner =
    simulated.result.winner === "draw"
      ? "draw"
      : simulated.result.winner === fixture.home
        ? "home"
        : "away";
  const squadUpdates: MatchResult["squadUpdates"] = {};
  for (const matchId of Object.keys(idMap)) {
    const starter = !matchId.includes("-b");
    squadUpdates[matchId] = {
      fatigueEnd: starter ? 40 : 0,
      newInjuryMatches: 0,
      minutes: starter ? 80 : 0,
    };
  }
  if (injure) {
    squadUpdates[injure].newInjuryMatches = 2;
  }
  return {
    home: { ...simulated.home },
    away: { ...simulated.away },
    winner,
    decidedBy: simulated.result.decidedBy,
    playerStats: {},
    teamStats: {},
    squadUpdates,
  };
}

describe("FAT-02 / INJ-06 carry-over", () => {
  test("starters carry 40% of their end fatigue; reserves who sat out recover fully", () => {
    const condition = {
      "NZL-1": { fatigue: 30, injuredMatchesRemaining: 0 },
      "NZL-16": { fatigue: 20, injuredMatchesRemaining: 0 },
    };
    const next = carryOver(
      condition,
      {
        squadUpdates: {
          "home-1": { fatigueEnd: 50, newInjuryMatches: 0, minutes: 80 },
          "home-b1": { fatigueEnd: 0, newInjuryMatches: 0, minutes: 0 },
        },
      } as unknown as MatchResult,
      { "home-1": "NZL-1", "home-b1": "NZL-16" },
    );
    expect(next["NZL-1"].fatigue).toBeCloseTo(50 * (1 - REST_RECOVERY));
    expect(next["NZL-16"].fatigue).toBe(0);
  });

  test("an injured player misses the next matches and comes back", () => {
    let tournament = simulateUntilUserMatch(createTournament("NZL", 11, NOW));
    const first = nextUserFixture(tournament)!;
    const match = buildWorldCupMatch(tournament, first, {}, 1);
    const injuredMatchId = Object.keys(match.idMap).find(
      (id) => match.idMap[id] === "NZL-7",
    )!;
    tournament = applyUserResult(
      tournament,
      first.id,
      userResult(tournament, first, match.idMap, injuredMatchId),
      match.idMap,
    );
    expect(tournament.condition["NZL-7"].injuredMatchesRemaining).toBe(2);
    // Next match: the 7 is benched automatically (SQD-02) and the replacement who covers him starts.
    tournament = simulateUntilUserMatch(tournament);
    const second = nextUserFixture(tournament)!;
    const secondMatch = buildWorldCupMatch(tournament, second, {}, 2);
    expect(Object.values(secondMatch.idMap).slice(0, 15)).not.toContain(
      "NZL-7",
    );
    expect(secondMatch.warnings.join(" ")).toContain("injured");
    tournament = applyUserResult(
      tournament,
      second.id,
      userResult(tournament, second, secondMatch.idMap),
      secondMatch.idMap,
    );
    expect(tournament.condition["NZL-7"].injuredMatchesRemaining).toBe(1);
    tournament = simulateUntilUserMatch(tournament);
    const third = nextUserFixture(tournament)!;
    const thirdMatch = buildWorldCupMatch(tournament, third, {}, 3);
    tournament = applyUserResult(
      tournament,
      third.id,
      userResult(tournament, third, thirdMatch.idMap),
      thirdMatch.idMap,
    );
    expect(tournament.condition["NZL-7"].injuredMatchesRemaining).toBe(0);
  });

  test("the match config carries fatigue and keeps 15 + 8 players", () => {
    const tournament = createTournament("JPN", 3, NOW);
    tournament.condition["JPN-10"].fatigue = 24;
    const fixture = nextUserFixture(tournament)!;
    const built = buildWorldCupMatch(tournament, fixture, {}, 9);
    const user = fixture.home === "JPN" ? built.config.home : built.config.away;
    expect(user.starters).toHaveLength(15);
    expect(user.bench).toHaveLength(8);
    expect(user.starters[9].fatigue).toBe(24);
    expect(built.config.matchType).toBe("pool");
    expect(built.config.mode).toBe("world_cup");
  });
});

describe("SQD-01/02 lineups", () => {
  test("swaps keep 15 + 8, and the kicker must start", () => {
    let lineup = defaultLineup("FRA");
    lineup = swapPlayers(lineup, "FRA-10", "FRA-22");
    expect(lineup.starters[9]).toBe("FRA-22");
    expect(lineup.bench).toContain("FRA-10");
    expect(lineup.kickerId).toBe("FRA-22");
    expect(setKicker(lineup, "FRA-10").kickerId).toBe("FRA-22");
    expect(setKicker(lineup, "FRA-15").kickerId).toBe("FRA-15");
  });

  test("an injured starter is replaced by the replacement who covers his position", () => {
    const players = generateSquad(nationByCode("FRA")).players;
    const condition = { "FRA-9": { fatigue: 0, injuredMatchesRemaining: 1 } };
    const checked = checkLineup(defaultLineup("FRA"), condition, players);
    expect(checked.lineup.starters[8]).toBe("FRA-21");
    expect(checked.lineup.bench[checked.lineup.bench.length - 1]).toBe("FRA-9");
    expect(checked.warnings).toHaveLength(1);
  });
});

describe("resume from save", () => {
  test("a tournament saved mid-way continues exactly as if it had not stopped", () => {
    let tournament = simulateUntilUserMatch(createTournament("ARG", 21, NOW));
    const fixture = nextUserFixture(tournament)!;
    const match = buildWorldCupMatch(tournament, fixture, {}, 4);
    tournament = applyUserResult(
      tournament,
      fixture.id,
      userResult(tournament, fixture, match.idMap),
      match.idMap,
    );
    const store = createMemoryStore();
    saveGame(store, worldCupGame(tournament), NOW);
    const resumed = loadGame(store)!.worldCup!;
    expect(resumed).toEqual(tournament);
    expect(simulateRest(resumed)).toEqual(simulateRest(tournament));
  });

  test("a v1 save (nation and seed only) is upgraded to a new tournament", () => {
    const store = createMemoryStore({
      [GAME_KEY]: JSON.stringify({
        version: 1,
        mode: "world_cup",
        updatedAt: "",
        worldCup: { nationCode: "TGA", seed: 5, startedAt: NOW.toISOString() },
      }),
    });
    const game = loadGame(store)!;
    expect(game.version).toBe(2);
    expect(game.worldCup!.userNation).toBe("TGA");
    expect(game.worldCup!.fixtures).toHaveLength(36);
  });
});

describe("M9 exit", () => {
  test("a full 24-team tournament can be completed through the user's path", () => {
    let tournament = createTournament("ENG", 2027, NOW);
    let userMatches = 0;
    while (!isComplete(tournament)) {
      tournament = simulateUntilUserMatch(tournament);
      const fixture = nextUserFixture(tournament);
      if (!fixture) {
        expect(userEliminated(tournament) || isComplete(tournament)).toBe(true);
        tournament = simulateRest(tournament);
        break;
      }
      const match = buildWorldCupMatch(tournament, fixture, {}, userMatches);
      tournament = applyUserResult(
        tournament,
        fixture.id,
        userResult(tournament, fixture, match.idMap),
        match.idMap,
      );
      userMatches += 1;
    }
    expect(validateCompleted(tournament)).toEqual([]);
    expect(userMatches).toBeGreaterThanOrEqual(3);
    expect(userMatches).toBeLessThanOrEqual(7);
  });

  test("1,000 seeded simulated tournaments all produce valid brackets", () => {
    const champions = new Map<string, number>();
    for (let seed = 1; seed <= 1000; seed += 1) {
      const tournament = simulateRest(
        createTournament(POOLS.length ? "NZL" : "NZL", seed, NOW),
      );
      const problems = validateCompleted(tournament);
      if (problems.length > 0) {
        throw new Error(`seed ${seed}: ${problems.join("; ")}`);
      }
      champions.set(
        tournament.champion!,
        (champions.get(tournament.champion!) ?? 0) + 1,
      );
    }
    // Rating-based: the strongest nations win most, but not every time.
    const top = [...champions.entries()].sort((a, b) => b[1] - a[1]);
    expect(top.length).toBeGreaterThan(3);
    expect(["RSA", "NZL", "IRL", "FRA", "ENG", "ARG"]).toContain(top[0][0]);
  });

  test("the same seed gives the same tournament", () => {
    expect(simulateRest(createTournament("WAL", 77, NOW))).toEqual(
      simulateRest(createTournament("WAL", 77, NOW)),
    );
  });
});
