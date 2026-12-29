// PRD 11.3 / 11.6: the World Cup save. Plain JSON so it can be stored and resumed as is.
import type { PoolId } from "../data/nations";
import type { MatchResult } from "../types/bridge";

export type Stage = "pool" | "r16" | "qf" | "sf" | "bronze" | "final";

export interface TeamScore {
  points: number;
  tries: number;
}

export interface FixtureResult {
  home: TeamScore;
  away: TeamScore;
  /** Nation code of the winner, or "draw" (pool matches only, MAT-04). */
  winner: string;
  decidedBy: MatchResult["decidedBy"];
  /** True when TournamentSimulator played it (TRN-01), false for the user's matches. */
  simulated: boolean;
}

export interface Fixture {
  id: string;
  stage: Stage;
  /** Playing order: pool rounds 1-3, R16 4, QF 5, SF 6, bronze final and final 7. */
  round: number;
  pool?: PoolId;
  /** Nation codes; knockout fixtures are created once both teams are known. */
  home: string;
  away: string;
  result?: FixtureResult;
}

/** FAT-02 / INJ-06: the user's squad between matches (simulated teams have none, FAT-05). */
export interface SquadCondition {
  /** Fatigue carried into the next match (0-100); starting stamina = 100 - fatigue. */
  fatigue: number;
  injuredMatchesRemaining: number;
}

/** SQD-01: the user's selection, by squad player id (e.g. "NZL-10"). */
export interface Lineup {
  starters: string[];
  bench: string[];
  kickerId: string;
}

export interface Tournament {
  version: number;
  /** Seed for the whole tournament: simulated results come from it (TRN-01). */
  seed: number;
  userNation: string;
  startedAt: string;
  fixtures: Fixture[];
  condition: Record<string, SquadCondition>;
  lineup: Lineup;
  halfLengthSeconds: 120 | 180 | 300;
  difficulty: "easy" | "normal" | "hard";
  /** Set once the final is played. */
  champion?: string;
}
