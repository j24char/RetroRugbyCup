// EXH-01: an exhibition setup and the match.start payload built from it.
import type {
  MatchConfig,
  PlayerDef,
  TeamDef,
  TeamSide,
} from "../types/bridge";
import { nationByCode } from "./nations";
import { STARTERS, generateSquad, type Squad } from "./squads";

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

/** Match-side ids follow the Godot convention: home-1..home-15, bench home-b1..home-b8. */
function teamDef(side: TeamSide, squad: Squad): TeamDef {
  const nation = nationByCode(squad.nationCode);
  const toDef = (index: number): PlayerDef => {
    const player = squad.players[index];
    const id =
      index < STARTERS
        ? `${side}-${index + 1}`
        : `${side}-b${index - STARTERS + 1}`;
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
      fatigue: 0,
      injuredMatchesRemaining: 0,
      skinTone: player.skinTone,
      hairStyle: player.hairStyle,
      hairColor: player.hairColor,
      facialHair: player.facialHair,
    };
  };
  const kickerIndex = squad.players.findIndex(
    (player) => player.id === squad.primaryKickerId,
  );
  return {
    id: side,
    name: nation.name,
    nationCode: nation.code,
    primaryColor: nation.primaryColor,
    secondaryColor: nation.secondaryColor,
    starters: squad.players.slice(0, STARTERS).map((_, index) => toDef(index)),
    bench: squad.players
      .slice(STARTERS)
      .map((_, index) => toDef(index + STARTERS)),
    primaryKickerId: toDef(kickerIndex >= 0 ? kickerIndex : 9).id,
  };
}

/** EXH-03: fresh squads (no fatigue or injuries). */
export function buildExhibitionConfig(
  setup: ExhibitionSetup,
  seed: number,
): MatchConfig {
  return {
    seed,
    mode: "exhibition",
    matchType: "friendly",
    halfLengthSeconds: setup.halfLengthSeconds,
    difficulty: setup.difficulty,
    userSide: setup.userSide,
    home: teamDef("home", generateSquad(nationByCode(setup.homeCode))),
    away: teamDef("away", generateSquad(nationByCode(setup.awayCode))),
  };
}
