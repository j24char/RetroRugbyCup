// A seeded MatchResult in Godot's shape, for screens that cannot run the engine (the web
// preview's stand-in). The score comes from TournamentSimulator (TRN-01).
import type {
  MatchConfig,
  MatchResult,
  PlayerMatchStats,
  TeamDef,
  TeamMatchStats,
} from "../types/bridge";
import { createRng } from "../data/squads";
import { emptyStats } from "../state/stats";
import { simulateMatch } from "../tournament/simulator";

const FULL_MATCH_MINUTES = 80;

function teamStats(
  points: number,
  tries: number,
  share: number,
): TeamMatchStats {
  return {
    finalScore: points,
    possessionPercent: Math.round(share * 1000) / 10,
    territoryPercent: Math.round(share * 1000) / 10,
    totalMetersGained: Math.round(200 + share * 300),
    tries,
    tacklesMade: Math.round(40 + (1 - share) * 40),
    tackleSuccessPercent: 85,
    ruckRetentionPercent: 90,
    penaltiesConceded: 4,
    scrumsWon: 3,
    scrumsLost: 1,
    lineoutsWon: 5,
    lineoutsLost: 1,
  };
}

function addPlayers(
  team: TeamDef,
  tries: number,
  rng: () => number,
  stats: Record<string, PlayerMatchStats>,
  updates: MatchResult["squadUpdates"],
): void {
  for (const player of team.starters) {
    stats[player.id] = {
      ...emptyStats(),
      minutesPlayed: FULL_MATCH_MINUTES,
      tacklesMade: Math.floor(rng() * 8),
      carries: Math.floor(rng() * 10),
    };
    updates[player.id] = {
      fatigueEnd: Math.round(25 + rng() * 35),
      newInjuryMatches: 0,
      minutes: FULL_MATCH_MINUTES,
    };
  }
  for (const player of team.bench) {
    stats[player.id] = emptyStats();
    updates[player.id] = { fatigueEnd: 0, newInjuryMatches: 0, minutes: 0 };
  }
  for (let index = 0; index < tries; index += 1) {
    // Backs (10-15) score most tries.
    const scorer = team.starters[9 + Math.floor(rng() * 6)];
    stats[scorer.id].tries += 1;
    stats[scorer.id].metersGained += 22;
  }
}

export function simulatedMatchResult(config: MatchConfig): MatchResult {
  const rng = createRng(config.seed);
  const match = simulateMatch(
    config.home.nationCode,
    config.away.nationCode,
    rng,
    config.matchType === "knockout",
  );
  const homeShare = 0.4 + rng() * 0.2;
  const playerStats: Record<string, PlayerMatchStats> = {};
  const squadUpdates: MatchResult["squadUpdates"] = {};
  addPlayers(config.home, match.home.tries, rng, playerStats, squadUpdates);
  addPlayers(config.away, match.away.tries, rng, playerStats, squadUpdates);
  const winner =
    match.result.winner === "draw"
      ? "draw"
      : match.result.winner === config.home.nationCode
        ? "home"
        : "away";
  return {
    home: { ...match.home },
    away: { ...match.away },
    winner,
    decidedBy: match.result.decidedBy,
    playerStats,
    teamStats: {
      home: teamStats(match.home.points, match.home.tries, homeShare),
      away: teamStats(match.away.points, match.away.tries, 1 - homeShare),
    },
    squadUpdates,
  };
}
