// PLY-04 / PLY-05: every nation's fictional 23-man squad, generated deterministically from
// the nation and a world seed. Attribute rules match Godot's AttributeGenerator: the nation
// rating, plus a position bias, plus seeded variance of +-8, clamped to 1-100.
import { BLOCKED_NAMES, NAME_MAX_LENGTH, NAME_POOLS } from "./names";
import type { Nation } from "./nations";

export const SQUAD_SIZE = 23;
export const STARTERS = 15;
export const ATTRIBUTE_VARIANCE = 8;
/** [ASSUMPTION] Replacements are rated slightly below the starters. */
export const BENCH_RATING_OFFSET = -3;
/** Natural positions of replacements 16-23: hooker, props, lock, back-row, 9, 10, centre. */
export const BENCH_POSITIONS = [2, 1, 3, 4, 7, 9, 10, 13];
export const DEFAULT_WORLD_SEED = 2027;

export const ATTRIBUTES = [
  "speed",
  "agility",
  "strength",
  "tackling",
  "passing",
  "kicking",
  "stamina",
] as const;
export type Attribute = (typeof ATTRIBUTES)[number];

export const POSITION_NAMES: Record<number, string> = {
  1: "Loosehead prop",
  2: "Hooker",
  3: "Tighthead prop",
  4: "Lock",
  5: "Lock",
  6: "Blindside flanker",
  7: "Openside flanker",
  8: "Number 8",
  9: "Scrum-half",
  10: "Fly-half",
  11: "Left wing",
  12: "Inside centre",
  13: "Outside centre",
  14: "Right wing",
  15: "Fullback",
};

export interface SquadPlayer {
  /** Stable id: nation code + shirt number, e.g. "NZL-10". */
  id: string;
  name: string;
  /** Shirt number 1-23. */
  number: number;
  /** Natural position 1-15 (replacements keep the position they cover). */
  position: number;
  speed: number;
  agility: number;
  strength: number;
  tackling: number;
  passing: number;
  kicking: number;
  stamina: number;
  skinTone: number;
  hairStyle: number;
  hairColor: number;
  facialHair: number;
}

export interface Squad {
  nationCode: string;
  players: SquadPlayer[];
  /** Default primary goal kicker: the 10. */
  primaryKickerId: string;
}

/** Same position biases as godot/scripts/players/attribute_generator.gd. */
export function positionBias(position: number): Record<Attribute, number> {
  const bias: Record<Attribute, number> = {
    speed: 0,
    agility: 0,
    strength: 0,
    tackling: 0,
    passing: 0,
    kicking: 0,
    stamina: 0,
  };
  if (position >= 1 && position <= 3) {
    bias.strength = 12;
    bias.tackling = 8;
  } else if (position === 4 || position === 5) {
    bias.strength = 15;
    bias.tackling = 10;
  } else if (position === 6 || position === 7) {
    bias.strength = 8;
    bias.tackling = 12;
  } else if (position === 8) {
    bias.strength = 10;
    bias.tackling = 8;
  } else if (position === 9) {
    bias.passing = 16;
  } else if (position === 10) {
    bias.passing = 15;
    bias.kicking = 15;
  } else if (position === 11 || position === 14) {
    bias.speed = 18;
  } else if (position === 12 || position === 13) {
    bias.agility = 10;
    bias.strength = 6;
    bias.tackling = 8;
  } else if (position === 15) {
    bias.speed = 6;
    bias.kicking = 12;
  }
  return bias;
}

/** Small seeded PRNG (mulberry32); the same seed always gives the same squad. */
export function createRng(seed: number): () => number {
  let state = seed >>> 0;
  return () => {
    state = (state + 0x6d2b79f5) >>> 0;
    let value = state;
    value = Math.imul(value ^ (value >>> 15), value | 1);
    value ^= value + Math.imul(value ^ (value >>> 7), value | 61);
    return ((value ^ (value >>> 14)) >>> 0) / 4294967296;
  };
}

export function hashString(text: string): number {
  let hash = 2166136261;
  for (let index = 0; index < text.length; index += 1) {
    hash ^= text.charCodeAt(index);
    hash = Math.imul(hash, 16777619);
  }
  return hash >>> 0;
}

function intBetween(rng: () => number, min: number, max: number): number {
  return min + Math.floor(rng() * (max - min + 1));
}

function pick<T>(rng: () => number, items: T[]): T {
  return items[Math.floor(rng() * items.length)];
}

function clamp(value: number, min: number, max: number): number {
  return Math.min(max, Math.max(min, value));
}

function uniqueName(
  rng: () => number,
  nation: Nation,
  used: Set<string>,
): string {
  const pool = NAME_POOLS[nation.nameStyle];
  for (let attempt = 0; attempt < 50; attempt += 1) {
    const name = `${pick(rng, pool.first)} ${pick(rng, pool.last)}`;
    if (
      name.length <= NAME_MAX_LENGTH &&
      !used.has(name) &&
      !BLOCKED_NAMES.has(name)
    ) {
      used.add(name);
      return name;
    }
  }
  const fallback = `${pick(rng, pool.first)} ${used.size + 1}`.slice(
    0,
    NAME_MAX_LENGTH,
  );
  used.add(fallback);
  return fallback;
}

export function generateSquad(
  nation: Nation,
  worldSeed: number = DEFAULT_WORLD_SEED,
): Squad {
  const rng = createRng(hashString(`${worldSeed}:${nation.code}`));
  const used = new Set<string>();
  const players: SquadPlayer[] = [];
  for (let number = 1; number <= SQUAD_SIZE; number += 1) {
    const position =
      number <= STARTERS ? number : BENCH_POSITIONS[number - STARTERS - 1];
    const rating =
      nation.rating + (number <= STARTERS ? 0 : BENCH_RATING_OFFSET);
    const bias = positionBias(position);
    const attributes = {} as Record<Attribute, number>;
    for (const attribute of ATTRIBUTES) {
      const variance = intBetween(rng, -ATTRIBUTE_VARIANCE, ATTRIBUTE_VARIANCE);
      attributes[attribute] = clamp(
        rating + bias[attribute] + variance,
        1,
        100,
      );
    }
    players.push({
      id: `${nation.code}-${number}`,
      name: uniqueName(rng, nation, used),
      number,
      position,
      ...attributes,
      skinTone: intBetween(rng, 0, 5),
      hairStyle: intBetween(rng, 1, 8),
      hairColor: intBetween(rng, 0, 7),
      facialHair: intBetween(rng, 0, 3),
    });
  }
  return {
    nationCode: nation.code,
    players,
    primaryKickerId: `${nation.code}-10`,
  };
}

/** Average of a player's seven attributes, for roster lists. */
export function overall(player: SquadPlayer): number {
  const total = ATTRIBUTES.reduce(
    (sum, attribute) => sum + player[attribute],
    0,
  );
  return Math.round(total / ATTRIBUTES.length);
}
