// M8 (PRD 11.4 "Stats", 11.6, 12): match history and cumulative stats, built from the
// MatchResult that Godot sends with match.full_time. Pure functions only; saving the
// history (expo-sqlite) arrives with the app's persistence work in M9/M10.
import type {
  MatchConfig,
  MatchResult,
  PlayerMatchStats,
  TeamSide,
} from "../types/bridge";

/** PRD 11.6: the app keeps the last 20 matches. */
export const MATCH_HISTORY_LIMIT = 20;

export interface PlayerInfo {
  /** The squad player behind this match id (e.g. "home-10" -> "NZL-10"), for career totals. */
  squadId?: string;
  name: string;
  team: TeamSide;
  teamName: string;
  nationCode: string;
}

export interface MatchRecord {
  id: string;
  playedAt: string;
  mode: MatchConfig["mode"];
  /** Set for World Cup matches so stats can be totalled per tournament. */
  tournamentId?: string;
  homeName: string;
  awayName: string;
  homeNation: string;
  awayNation: string;
  result: MatchResult;
  players: Record<string, PlayerInfo>;
}

export type StatKey = keyof PlayerMatchStats;

export interface PlayerTotals extends PlayerMatchStats {
  id: string;
  name: string;
  teamName: string;
  nationCode: string;
  matches: number;
}

const STAT_KEYS: StatKey[] = [
  "tries",
  "tryAssists",
  "conversionsMade",
  "conversionsAttempted",
  "penaltyGoalsMade",
  "penaltyGoalsAttempted",
  "dropGoals",
  "penaltiesConceded",
  "metersGained",
  "carries",
  "passesCompleted",
  "tacklesMade",
  "tacklesMissed",
  "lineBreaks",
  "turnoversWon",
  "minutesPlayed",
];

/** Builds the stored record from the config the app sent and Godot's result. */
export function buildMatchRecord(
  config: MatchConfig,
  result: MatchResult,
  meta: {
    id: string;
    playedAt: string;
    tournamentId?: string;
    /** Match id -> squad id (from buildMatchConfig); players without one keep the match id. */
    idMap?: Record<string, string>;
  },
): MatchRecord {
  const players: Record<string, PlayerInfo> = {};
  for (const side of ["home", "away"] as const) {
    const team = config[side];
    for (const player of [...team.starters, ...team.bench]) {
      players[player.id] = {
        squadId: meta.idMap?.[player.id],
        name: player.name,
        team: side,
        teamName: team.name,
        nationCode: team.nationCode,
      };
    }
  }
  return {
    id: meta.id,
    playedAt: meta.playedAt,
    mode: config.mode,
    tournamentId: meta.tournamentId,
    homeName: config.home.name,
    awayName: config.away.name,
    homeNation: config.home.nationCode,
    awayNation: config.away.nationCode,
    result,
    players,
  };
}

/** Newest first, at most MATCH_HISTORY_LIMIT records; returns a new array. */
export function addToHistory(
  history: MatchRecord[],
  record: MatchRecord,
  limit: number = MATCH_HISTORY_LIMIT,
): MatchRecord[] {
  return [record, ...history.filter((item) => item.id !== record.id)].slice(
    0,
    limit,
  );
}

/** Players who were on the pitch (minutes > 0) or did anything count as having played. */
function played(stats: PlayerMatchStats): boolean {
  return STAT_KEYS.some((key) => stats[key] > 0);
}

/**
 * Cumulative player stats across records (all of them, or one tournament's). Totals are per
 * squad player (match ids like "home-10" change from match to match; squad ids do not).
 */
export function aggregatePlayers(
  records: MatchRecord[],
  tournamentId?: string,
): Record<string, PlayerTotals> {
  let totals: Record<string, PlayerTotals> = {};
  for (const record of records) {
    if (tournamentId !== undefined && record.tournamentId !== tournamentId) {
      continue;
    }
    totals = addToTotals(totals, record);
  }
  return totals;
}

/** PRD 11.6 career stats: adds one match to running totals (returns a new object). */
export function addToTotals(
  current: Record<string, PlayerTotals>,
  record: MatchRecord,
): Record<string, PlayerTotals> {
  const totals: Record<string, PlayerTotals> = {};
  for (const [key, value] of Object.entries(current)) {
    totals[key] = { ...value };
  }
  for (const [matchId, stats] of Object.entries(record.result.playerStats)) {
    if (!played(stats)) {
      continue;
    }
    const info = record.players[matchId];
    const id = info?.squadId ?? matchId;
    const entry =
      totals[id] ??
      (totals[id] = {
        id,
        name: info?.name ?? id,
        teamName: info?.teamName ?? "",
        nationCode: info?.nationCode ?? "",
        matches: 0,
        ...emptyStats(),
      });
    entry.matches += 1;
    for (const key of STAT_KEYS) {
      entry[key] = round1(entry[key] + stats[key]);
    }
  }
  return totals;
}

export function emptyStats(): PlayerMatchStats {
  const stats = {} as PlayerMatchStats;
  for (const key of STAT_KEYS) {
    stats[key] = 0;
  }
  return stats;
}

/** PRD 11.4: leaders (tries, tackles, metres). Highest first; zeros left out; ties by name. */
export function leaders(
  totals: Record<string, PlayerTotals>,
  stat: StatKey,
  count = 5,
): PlayerTotals[] {
  return Object.values(totals)
    .filter((entry) => entry[stat] > 0)
    .sort((a, b) => b[stat] - a[stat] || a.name.localeCompare(b.name))
    .slice(0, count);
}

export interface MatchSummaryLine {
  label: string;
  home: string;
  away: string;
}

/** The post-match "key stats" rows for one record (PRD 11.4 / 12 team stats). */
export function matchSummary(record: MatchRecord): MatchSummaryLine[] {
  const home = record.result.teamStats.home;
  const away = record.result.teamStats.away;
  if (!home || !away) {
    return [];
  }
  const pct = (value: number) => `${Math.round(value)}%`;
  return [
    { label: "Score", home: `${home.finalScore}`, away: `${away.finalScore}` },
    { label: "Tries", home: `${home.tries}`, away: `${away.tries}` },
    {
      label: "Possession",
      home: pct(home.possessionPercent),
      away: pct(away.possessionPercent),
    },
    {
      label: "Territory",
      home: pct(home.territoryPercent),
      away: pct(away.territoryPercent),
    },
    {
      label: "Metres",
      home: `${Math.round(home.totalMetersGained)}`,
      away: `${Math.round(away.totalMetersGained)}`,
    },
    {
      label: "Tackles",
      home: `${home.tacklesMade} (${pct(home.tackleSuccessPercent)})`,
      away: `${away.tacklesMade} (${pct(away.tackleSuccessPercent)})`,
    },
    {
      label: "Ruck retention",
      home: pct(home.ruckRetentionPercent),
      away: pct(away.ruckRetentionPercent),
    },
    {
      label: "Penalties",
      home: `${home.penaltiesConceded}`,
      away: `${away.penaltiesConceded}`,
    },
    {
      label: "Scrums won/lost",
      home: `${home.scrumsWon}/${home.scrumsLost}`,
      away: `${away.scrumsWon}/${away.scrumsLost}`,
    },
    {
      label: "Lineouts won/lost",
      home: `${home.lineoutsWon}/${home.lineoutsLost}`,
      away: `${away.lineoutsWon}/${away.lineoutsLost}`,
    },
  ];
}

/** Try scorers of one match, for the post-match "scorers" line. */
export function tryScorers(
  record: MatchRecord,
): { name: string; team: TeamSide; tries: number }[] {
  return Object.entries(record.result.playerStats)
    .filter(([, stats]) => stats.tries > 0)
    .map(([id, stats]) => ({
      name: record.players[id]?.name ?? id,
      team: record.players[id]?.team ?? "home",
      tries: stats.tries,
    }))
    .sort((a, b) => b.tries - a.tries || a.name.localeCompare(b.name));
}

function round1(value: number): number {
  return Math.round(value * 10) / 10;
}
