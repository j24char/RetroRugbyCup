// TRN-01 TournamentSimulator: seeded, rating-based results with try counts (so bonus points
// work) for every match the user does not play. [ASSUMPTION] model values below.
import { nationByCode } from "../data/nations";
import { createRng, hashString } from "../data/squads";
import type { FixtureResult } from "./types";

/** Average tries for an even match, and how much each rating point of advantage adds. */
export const SIM_BASE_TRIES = 2.4;
export const SIM_TRIES_PER_RATING = 0.07;
export const SIM_MIN_TRIES = 0.2;
export const SIM_CONVERSION_RATE = 0.7;
export const SIM_BASE_PENALTY_GOALS = 1.6;
export const SIM_DROP_GOAL_CHANCE = 0.08;
/** Knockout draws: extra time decides most; otherwise the shootout (MAT-04). */
export const SIM_EXTRA_TIME_DECIDES = 0.8;

export interface SimTeamResult {
  points: number;
  tries: number;
  conversions: number;
  penaltyGoals: number;
  dropGoals: number;
}

/** Knuth's Poisson draw: fine for the small means used here. */
function poisson(rng: () => number, mean: number): number {
  const limit = Math.exp(-mean);
  let product = rng();
  let count = 0;
  while (product > limit) {
    count += 1;
    product *= rng();
  }
  return count;
}

function binomial(rng: () => number, trials: number, chance: number): number {
  let hits = 0;
  for (let index = 0; index < trials; index += 1) {
    hits += rng() < chance ? 1 : 0;
  }
  return hits;
}

function teamScore(rng: () => number, ratingEdge: number): SimTeamResult {
  const tries = poisson(
    rng,
    Math.max(SIM_MIN_TRIES, SIM_BASE_TRIES + ratingEdge * SIM_TRIES_PER_RATING),
  );
  const conversions = binomial(rng, tries, SIM_CONVERSION_RATE);
  const penaltyGoals = poisson(rng, SIM_BASE_PENALTY_GOALS);
  const dropGoals = rng() < SIM_DROP_GOAL_CHANCE ? 1 : 0;
  return {
    points: tries * 5 + conversions * 2 + penaltyGoals * 3 + dropGoals * 3,
    tries,
    conversions,
    penaltyGoals,
    dropGoals,
  };
}

export function fixtureRng(seed: number, fixtureId: string): () => number {
  return createRng(hashString(`${seed}:${fixtureId}`));
}

export interface SimulatedMatch {
  home: SimTeamResult;
  away: SimTeamResult;
  result: FixtureResult;
}

/** One match between two nations. Knockouts never end level (extra time, then shootout). */
export function simulateMatch(
  homeCode: string,
  awayCode: string,
  rng: () => number,
  knockout: boolean,
): SimulatedMatch {
  const homeRating = nationByCode(homeCode).rating;
  const awayRating = nationByCode(awayCode).rating;
  const home = teamScore(rng, homeRating - awayRating);
  const away = teamScore(rng, awayRating - homeRating);
  let decidedBy: FixtureResult["decidedBy"] = "regulation";
  if (knockout && home.points === away.points) {
    const homeChance = 0.5 + (homeRating - awayRating) / 200;
    const homeWins = rng() < homeChance;
    if (rng() < SIM_EXTRA_TIME_DECIDES) {
      decidedBy = "extra_time";
      const winner = homeWins ? home : away;
      winner.penaltyGoals += 1;
      winner.points += 3;
    } else {
      // The shootout does not change the score; the winner is recorded separately.
      decidedBy = "kick_shootout";
      return finish(
        homeCode,
        awayCode,
        home,
        away,
        decidedBy,
        homeWins ? homeCode : awayCode,
      );
    }
  }
  return finish(homeCode, awayCode, home, away, decidedBy);
}

function finish(
  homeCode: string,
  awayCode: string,
  home: SimTeamResult,
  away: SimTeamResult,
  decidedBy: FixtureResult["decidedBy"],
  shootoutWinner?: string,
): SimulatedMatch {
  const winner =
    shootoutWinner ??
    (home.points > away.points
      ? homeCode
      : away.points > home.points
        ? awayCode
        : "draw");
  return {
    home,
    away,
    result: {
      home: { points: home.points, tries: home.tries },
      away: { points: away.points, tries: away.tries },
      winner,
      decidedBy,
      simulated: true,
    },
  };
}
