// EXH-01 / TRN-07: the match.start payload for an exhibition or a World Cup match, built from
// the generated squads, the user's lineup (SQD-01), carried condition (FAT-02, INJ-06) and
// name / look overrides (PLY-04).
import type {
  MatchConfig,
  PlayerDef,
  TeamDef,
  TeamSide,
} from "../types/bridge";
import type { Lineup, SquadCondition } from "../tournament/types";
import { nationByCode } from "./nations";
import { applyOverride, type Overrides } from "./overrides";
import { STARTERS, generateSquad, type SquadPlayer } from "./squads";

export type HalfLength = MatchConfig["halfLengthSeconds"];
export type Difficulty = MatchConfig["difficulty"];

export const HALF_LENGTHS: HalfLength[] = [120, 180, 300];
export const DIFFICULTIES: Difficulty[] = ["easy", "normal", "hard"];

export interface ExhibitionSetup {
  homeCode: string;
  awayCode: string;
  userSide: TeamSide;
  halfLengthSeconds: HalfLength;
  difficulty: Difficulty;
}

export const DEFAULT_EXHIBITION: ExhibitionSetup = {
  homeCode: "NZL",
  awayCode: "AUS",
  userSide: "home",
  halfLengthSeconds: 180,
  difficulty: "normal",
};

export function isValidSetup(setup: ExhibitionSetup): boolean {
  return (
    setup.homeCode !== setup.awayCode &&
    HALF_LENGTHS.includes(setup.halfLengthSeconds) &&
    DIFFICULTIES.includes(setup.difficulty)
  );
}

export interface TeamOptions {
  lineup?: Lineup;
  condition?: Record<string, SquadCondition>;
}

export interface BuiltMatch {
  config: MatchConfig;
  /** Match id ("home-10") -> squad id ("NZL-10"), for squad updates and career stats. */
  idMap: Record<string, string>;
}

/** Match-side ids follow the Godot convention: home-1..home-15, bench home-b1..home-b8. */
function teamDef(
  side: TeamSide,
  nationCode: string,
  options: TeamOptions,
  overrides: Overrides,
  idMap: Record<string, string>,
): TeamDef {
  const nation = nationByCode(nationCode);
  const squad = generateSquad(nation);
  const byId = new Map(squad.players.map((player) => [player.id, player]));
  const order = options.lineup
    ? [...options.lineup.starters, ...options.lineup.bench]
    : squad.players.map((player) => player.id);
  const kickerSquadId = options.lineup?.kickerId ?? squad.primaryKickerId;
  let kickerMatchId = `${side}-10`;
  const toDef = (squadId: string, index: number): PlayerDef => {
    const player: SquadPlayer = applyOverride(
      byId.get(squadId)!,
      overrides[squadId],
    );
    const id =
      index < STARTERS
        ? `${side}-${index + 1}`
        : `${side}-b${index - STARTERS + 1}`;
    idMap[id] = squadId;
    if (squadId === kickerSquadId && index < STARTERS) {
      kickerMatchId = id;
    }
    const condition = options.condition?.[squadId];
    return {
      id,
      name: player.name,
      speed: player.speed,
      agility: player.agility,
      strength: player.strength,
      tackling: player.tackling,
      passing: player.passing,
      kicking: player.kicking,
      stamina: player.stamina,
      fatigue: Math.round(condition?.fatigue ?? 0),
      injuredMatchesRemaining: condition?.injuredMatchesRemaining ?? 0,
      skinTone: player.skinTone,
      hairStyle: player.hairStyle,
      hairColor: player.hairColor,
      facialHair: player.facialHair,
    };
  };
  const players = order.map(toDef);
  return {
    id: side,
    name: nation.name,
    nationCode: nation.code,
    primaryColor: nation.primaryColor,
    secondaryColor: nation.secondaryColor,
    starters: players.slice(0, STARTERS),
    bench: players.slice(STARTERS),
    primaryKickerId: kickerMatchId,
  };
}

export interface MatchRequest {
  mode: MatchConfig["mode"];
  matchType: MatchConfig["matchType"];
  homeCode: string;
  awayCode: string;
  userSide: TeamSide;
  halfLengthSeconds: HalfLength;
  difficulty: Difficulty;
  seed: number;
  home?: TeamOptions;
  away?: TeamOptions;
  overrides?: Overrides;
}

export function buildMatch(request: MatchRequest): BuiltMatch {
  const idMap: Record<string, string> = {};
  const overrides = request.overrides ?? {};
  const config: MatchConfig = {
    seed: request.seed,
    mode: request.mode,
    matchType: request.matchType,
    halfLengthSeconds: request.halfLengthSeconds,
    difficulty: request.difficulty,
    userSide: request.userSide,
    home: teamDef(
      "home",
      request.homeCode,
      request.home ?? {},
      overrides,
      idMap,
    ),
    away: teamDef(
      "away",
      request.awayCode,
      request.away ?? {},
      overrides,
      idMap,
    ),
  };
  return { config, idMap };
}

/** EXH-03: fresh squads (no fatigue or injuries); the user may still pick his lineup. */
export function buildExhibitionMatch(
  setup: ExhibitionSetup,
  seed: number,
  userLineup?: Lineup,
  overrides?: Overrides,
): BuiltMatch {
  const user: TeamOptions = { lineup: userLineup };
  return buildMatch({
    mode: "exhibition",
    matchType: "friendly",
    homeCode: setup.homeCode,
    awayCode: setup.awayCode,
    userSide: setup.userSide,
    halfLengthSeconds: setup.halfLengthSeconds,
    difficulty: setup.difficulty,
    seed,
    home: setup.userSide === "home" ? user : {},
    away: setup.userSide === "away" ? user : {},
    overrides,
  });
}

export function buildExhibitionConfig(
  setup: ExhibitionSetup,
  seed: number,
): MatchConfig {
  return buildExhibitionMatch(setup, seed).config;
}
