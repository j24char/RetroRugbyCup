// PRD 11.3: the World Cup as data. Pool fixtures (TRN-02), results (simulated, TRN-01, or the
// user's, TRN-08), the Round of 16 from the official bracket (TRN-05/06), then QF, SF, bronze
// final and final. Every function returns a new Tournament; nothing is mutated.
import bracketFile from "../data/bracket.json";
import {
  NATIONS,
  POOLS,
  nationByCode,
  nationsInPool,
  type PoolId,
} from "../data/nations";
import { generateSquad } from "../data/squads";
import type { MatchResult } from "../types/bridge";
import {
  DEFAULT_WORLD_CUP_HALF_SECONDS,
  POOL_ROUNDS,
  REST_RECOVERY,
  ROUND_FINALS,
  ROUND_QF,
  ROUND_R16,
  ROUND_SF,
} from "./constants";
import { defaultLineup } from "./lineup";
import { poolTable, rankThirds, type TableRow } from "./standings";
import { fixtureRng, simulateMatch } from "./simulator";
import type {
  Fixture,
  FixtureResult,
  SquadCondition,
  Stage,
  Tournament,
} from "./types";

export const TOURNAMENT_VERSION = 1;

interface SlotMatch {
  id: string;
  home: string;
  away: string;
}

interface BracketFile {
  roundOf16: SlotMatch[];
  quarterFinals: SlotMatch[];
  semiFinals: SlotMatch[];
  bronzeFinal: SlotMatch;
  final: SlotMatch;
  thirdPlace: Record<string, Record<string, string>>;
}

export const BRACKET = bracketFile as unknown as BracketFile;

export function createTournament(
  userNation: string,
  seed: number,
  startedAt: Date = new Date(),
): Tournament {
  nationByCode(userNation);
  const fixtures: Fixture[] = [];
  POOL_ROUNDS.forEach((round, roundIndex) => {
    for (const pool of POOLS) {
      const teams = nationsInPool(pool);
      round.forEach(([homeSeed, awaySeed], matchIndex) => {
        fixtures.push({
          id: `P${pool}-R${roundIndex + 1}-${matchIndex + 1}`,
          stage: "pool",
          round: roundIndex + 1,
          pool,
          home: teams[homeSeed - 1].code,
          away: teams[awaySeed - 1].code,
        });
      });
    }
  });
  const condition: Record<string, SquadCondition> = {};
  for (const player of generateSquad(nationByCode(userNation)).players) {
    condition[player.id] = { fatigue: 0, injuredMatchesRemaining: 0 };
  }
  return {
    version: TOURNAMENT_VERSION,
    seed,
    userNation,
    startedAt: startedAt.toISOString(),
    fixtures,
    condition,
    lineup: defaultLineup(userNation),
    halfLengthSeconds: DEFAULT_WORLD_CUP_HALF_SECONDS,
    difficulty: "normal",
  };
}

export const STAGE_NAMES: Record<Stage, string> = {
  pool: "Pool",
  r16: "Round of 16",
  qf: "Quarter-final",
  sf: "Semi-final",
  bronze: "Bronze final",
  final: "Final",
};

export function involvesUser(
  tournament: Tournament,
  fixture: Fixture,
): boolean {
  return (
    fixture.home === tournament.userNation ||
    fixture.away === tournament.userNation
  );
}

/** The user's next match (both teams known), or undefined when they are out or it is over. */
export function nextUserFixture(tournament: Tournament): Fixture | undefined {
  return tournament.fixtures.find(
    (fixture) => !fixture.result && involvesUser(tournament, fixture),
  );
}

export function isComplete(tournament: Tournament): boolean {
  return tournament.champion !== undefined;
}

/** TRN-09: the user's nation is out (no match left for them while the tournament goes on). */
export function userEliminated(tournament: Tournament): boolean {
  return (
    !isComplete(tournament) &&
    nextUserFixture(tournament) === undefined &&
    allPoolDone(tournament)
  );
}

function allPoolDone(tournament: Tournament): boolean {
  return tournament.fixtures
    .filter((fixture) => fixture.stage === "pool")
    .every((fixture) => fixture.result);
}

function withResult(
  tournament: Tournament,
  fixtureId: string,
  result: FixtureResult,
): Tournament {
  return {
    ...tournament,
    fixtures: tournament.fixtures.map((fixture) =>
      fixture.id === fixtureId ? { ...fixture, result } : fixture,
    ),
  };
}

function simulateFixture(tournament: Tournament, fixture: Fixture): Tournament {
  const simulated = simulateMatch(
    fixture.home,
    fixture.away,
    fixtureRng(tournament.seed, fixture.id),
    fixture.stage !== "pool",
  );
  return withResult(tournament, fixture.id, simulated.result);
}

/**
 * Simulates every other match up to and including the round of the user's next match
 * ("Sim to next match"), creating knockout rounds as they become known.
 */
export function simulateUntilUserMatch(tournament: Tournament): Tournament {
  let current = advance(tournament);
  for (;;) {
    const next = nextUserFixture(current);
    const pending = current.fixtures.filter(
      (fixture) =>
        !fixture.result &&
        !involvesUser(current, fixture) &&
        (next === undefined || fixture.round <= next.round),
    );
    if (pending.length === 0) {
      return current;
    }
    for (const fixture of pending) {
      current = simulateFixture(current, fixture);
    }
    current = advance(current);
    if (next !== undefined) {
      return current;
    }
  }
}

/** TRN-09 "Sim rest of tournament" (and tests): plays everything, the user's matches too. */
export function simulateRest(tournament: Tournament): Tournament {
  let current = advance(tournament);
  while (!isComplete(current)) {
    const pending = current.fixtures.filter((fixture) => !fixture.result);
    if (pending.length === 0) {
      throw new Error(
        "Tournament stalled: no fixtures to play and no champion",
      );
    }
    const round = Math.min(...pending.map((fixture) => fixture.round));
    for (const fixture of pending.filter((item) => item.round === round)) {
      current = simulateFixture(current, fixture);
    }
    current = advance(current);
  }
  return current;
}

// ---- results of the user's matches (TRN-08, FAT-02, INJ-06) --------------------------------

/**
 * Records the user's match from Godot's MatchResult. `idMap` maps match ids ("home-10") to
 * squad ids ("NZL-10") for the squad updates.
 */
export function applyUserResult(
  tournament: Tournament,
  fixtureId: string,
  result: MatchResult,
  idMap: Record<string, string>,
): Tournament {
  const fixture = tournament.fixtures.find((item) => item.id === fixtureId);
  if (!fixture || fixture.result) {
    throw new Error(`Fixture ${fixtureId} is not waiting for a result`);
  }
  const winner =
    result.winner === "draw"
      ? fixture.stage === "pool"
        ? "draw"
        : fixture.home
      : result.winner === "home"
        ? fixture.home
        : fixture.away;
  const recorded: FixtureResult = {
    home: { points: result.home.points, tries: result.home.tries },
    away: { points: result.away.points, tries: result.away.tries },
    winner,
    decidedBy: result.decidedBy,
    simulated: false,
  };
  const updated = withResult(tournament, fixtureId, recorded);
  return advance({
    ...updated,
    condition: carryOver(tournament.condition, result, idMap),
  });
}

/**
 * FAT-02: fatigue_next = fatigue_end x (1 - REST_RECOVERY); reserves who did not play end at 0.
 * INJ-06: players already injured miss this match (one fewer to go); new Match Injuries set
 * the count for the matches after it.
 */
export function carryOver(
  condition: Record<string, SquadCondition>,
  result: MatchResult,
  idMap: Record<string, string>,
): Record<string, SquadCondition> {
  const next: Record<string, SquadCondition> = {};
  for (const [id, current] of Object.entries(condition)) {
    next[id] = {
      fatigue: 0,
      injuredMatchesRemaining: Math.max(0, current.injuredMatchesRemaining - 1),
    };
  }
  for (const [matchId, update] of Object.entries(result.squadUpdates)) {
    const squadId = idMap[matchId];
    if (!squadId || !next[squadId]) {
      continue;
    }
    next[squadId].fatigue =
      Math.round(update.fatigueEnd * (1 - REST_RECOVERY) * 10) / 10;
    if (update.newInjuryMatches > 0) {
      next[squadId].injuredMatchesRemaining = update.newInjuryMatches;
    }
  }
  return next;
}

// ---- knockout rounds -------------------------------------------------------------------------

/** Pool finishing positions, e.g. { A1: "NZL", A2: "AUS", A3: ... }. */
export function poolPositions(tournament: Tournament): Record<string, string> {
  const positions: Record<string, string> = {};
  for (const pool of POOLS) {
    poolTable(pool, tournament.fixtures).forEach((row, index) => {
      positions[`${pool}${index + 1}`] = row.code;
    });
  }
  return positions;
}

/** TRN-05: the four best third-placed teams, best first. */
export function bestThirds(
  tournament: Tournament,
): { pool: PoolId; row: TableRow }[] {
  const thirds = POOLS.map((pool) => ({
    pool,
    row: poolTable(pool, tournament.fixtures)[2],
  }));
  return rankThirds(thirds).slice(0, 4);
}

/** TRN-06: the eight Round of 16 matches, from bracket.json. */
export function roundOf16(tournament: Tournament): Fixture[] {
  const positions = poolPositions(tournament);
  const qualified = bestThirds(tournament)
    .map((third) => third.pool)
    .sort()
    .join("");
  const thirdSlots = BRACKET.thirdPlace[qualified];
  if (!thirdSlots) {
    throw new Error(`No bracket row for third-placed teams from ${qualified}`);
  }
  const resolve = (slot: string): string => {
    if (slot.startsWith("3RD:")) {
      return positions[thirdSlots[slot.slice(4)]];
    }
    return positions[slot];
  };
  return BRACKET.roundOf16.map((match) => ({
    id: match.id,
    stage: "r16" as Stage,
    round: ROUND_R16,
    home: resolve(match.home),
    away: resolve(match.away),
  }));
}

function winnerOf(fixture: Fixture): string {
  return fixture.result!.winner;
}

function loserOf(fixture: Fixture): string {
  return fixture.result!.winner === fixture.home ? fixture.away : fixture.home;
}

function nextRound(
  tournament: Tournament,
  matches: SlotMatch[],
  stage: Stage,
  round: number,
): Fixture[] {
  const byId = new Map(
    tournament.fixtures.map((fixture) => [fixture.id, fixture]),
  );
  const resolve = (slot: string): string => {
    const source = byId.get(slot.slice(2))!;
    return slot.startsWith("W:") ? winnerOf(source) : loserOf(source);
  };
  return matches.map((match) => ({
    id: match.id,
    stage,
    round,
    home: resolve(match.home),
    away: resolve(match.away),
  }));
}

function stageDone(tournament: Tournament, stage: Stage): boolean {
  const fixtures = tournament.fixtures.filter(
    (fixture) => fixture.stage === stage,
  );
  return fixtures.length > 0 && fixtures.every((fixture) => fixture.result);
}

function hasStage(tournament: Tournament, stage: Stage): boolean {
  return tournament.fixtures.some((fixture) => fixture.stage === stage);
}

/** Creates the next knockout round once the previous one is complete; crowns the champion. */
export function advance(tournament: Tournament): Tournament {
  let current = tournament;
  if (allPoolDone(current) && !hasStage(current, "r16")) {
    current = {
      ...current,
      fixtures: [...current.fixtures, ...roundOf16(current)],
    };
  }
  if (stageDone(current, "r16") && !hasStage(current, "qf")) {
    current = {
      ...current,
      fixtures: [
        ...current.fixtures,
        ...nextRound(current, BRACKET.quarterFinals, "qf", ROUND_QF),
      ],
    };
  }
  if (stageDone(current, "qf") && !hasStage(current, "sf")) {
    current = {
      ...current,
      fixtures: [
        ...current.fixtures,
        ...nextRound(current, BRACKET.semiFinals, "sf", ROUND_SF),
      ],
    };
  }
  if (stageDone(current, "sf") && !hasStage(current, "final")) {
    current = {
      ...current,
      fixtures: [
        ...current.fixtures,
        ...nextRound(current, [BRACKET.bronzeFinal], "bronze", ROUND_FINALS),
        ...nextRound(current, [BRACKET.final], "final", ROUND_FINALS),
      ],
    };
  }
  const final = current.fixtures.find((fixture) => fixture.stage === "final");
  if (final?.result && current.champion === undefined) {
    current = { ...current, champion: final.result.winner };
  }
  return current;
}

/** Checks the structure a finished tournament must have (used by the 1,000-tournament test). */
export function validateCompleted(tournament: Tournament): string[] {
  const problems: string[] = [];
  const count = (stage: Stage) =>
    tournament.fixtures.filter((fixture) => fixture.stage === stage).length;
  const expected: [Stage, number][] = [
    ["pool", 36],
    ["r16", 8],
    ["qf", 4],
    ["sf", 2],
    ["bronze", 1],
    ["final", 1],
  ];
  for (const [stage, number] of expected) {
    if (count(stage) !== number) {
      problems.push(`${stage}: ${count(stage)} fixtures, expected ${number}`);
    }
  }
  if (tournament.fixtures.some((fixture) => !fixture.result)) {
    problems.push("unplayed fixtures");
  }
  const r16Teams = tournament.fixtures
    .filter((fixture) => fixture.stage === "r16")
    .flatMap((fixture) => [fixture.home, fixture.away]);
  if (new Set(r16Teams).size !== 16) {
    problems.push("Round of 16 does not have 16 different teams");
  }
  for (const fixture of tournament.fixtures) {
    if (fixture.stage !== "pool" && fixture.result?.winner === "draw") {
      problems.push(`${fixture.id} ended level`);
    }
    if (fixture.home === fixture.away) {
      problems.push(`${fixture.id} has the same team twice`);
    }
  }
  const final = tournament.fixtures.find(
    (fixture) => fixture.stage === "final",
  );
  if (
    !tournament.champion ||
    !final ||
    tournament.champion !== final.result?.winner
  ) {
    problems.push("champion is not the winner of the final");
  }
  if (!NATIONS.some((nation) => nation.code === tournament.champion)) {
    problems.push("unknown champion");
  }
  return problems;
}
