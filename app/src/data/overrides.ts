// PLY-04: the user can rename any player and change his look; attributes stay as generated.
// Overrides are kept by squad player id and apply in every mode.
import { NAME_MAX_LENGTH } from "./names";
import type { SquadPlayer } from "./squads";

export interface PlayerOverride {
  name?: string;
  skinTone?: number;
  hairStyle?: number;
  hairColor?: number;
  facialHair?: number;
}

export type Overrides = Record<string, PlayerOverride>;

/** Appearance ranges accepted by Godot's PlayerDefinition. */
export const APPEARANCE_RANGES = {
  skinTone: { min: 0, max: 5 },
  hairStyle: { min: 1, max: 8 },
  hairColor: { min: 0, max: 7 },
  facialHair: { min: 0, max: 3 },
} as const;

export type AppearanceKey = keyof typeof APPEARANCE_RANGES;

/** PLY-04 "simple profanity blocklist": names containing these are refused. */
const BLOCKED_WORDS = [
  "fuck",
  "shit",
  "cunt",
  "bitch",
  "bastard",
  "dick",
  "piss",
  "wank",
  "slut",
  "whore",
  "nigg",
  "fag",
  "retard",
];

export type NameCheck =
  { ok: true; name: string } | { ok: false; reason: string };

export function checkName(raw: string): NameCheck {
  const name = raw.replace(/\s+/g, " ").trim();
  if (name.length === 0) {
    return { ok: false, reason: "ENTER A NAME" };
  }
  if (name.length > NAME_MAX_LENGTH) {
    return { ok: false, reason: `MAX ${NAME_MAX_LENGTH} LETTERS` };
  }
  if (!/^[A-Za-z0-9 .'-]+$/.test(name)) {
    return { ok: false, reason: "LETTERS, NUMBERS, SPACE . ' - ONLY" };
  }
  const squashed = name.toLowerCase().replace(/[^a-z]/g, "");
  if (BLOCKED_WORDS.some((word) => squashed.includes(word))) {
    return { ok: false, reason: "PLEASE CHOOSE ANOTHER NAME" };
  }
  return { ok: true, name };
}

export function cycleAppearance(
  key: AppearanceKey,
  value: number,
  step: 1 | -1,
): number {
  const { min, max } = APPEARANCE_RANGES[key];
  const span = max - min + 1;
  return min + ((((value - min + step) % span) + span) % span);
}

export function applyOverride(
  player: SquadPlayer,
  override: PlayerOverride | undefined,
): SquadPlayer {
  if (!override) {
    return player;
  }
  return { ...player, ...override };
}

export function withOverrides(
  players: SquadPlayer[],
  overrides: Overrides,
): SquadPlayer[] {
  return players.map((player) => applyOverride(player, overrides[player.id]));
}

/** Stores an override; an override equal to the generated player is dropped. */
export function setOverride(
  overrides: Overrides,
  base: SquadPlayer,
  change: PlayerOverride,
): Overrides {
  const merged = { ...(overrides[base.id] ?? {}), ...change };
  const cleaned: PlayerOverride = {};
  for (const key of [
    "name",
    "skinTone",
    "hairStyle",
    "hairColor",
    "facialHair",
  ] as const) {
    if (merged[key] !== undefined && merged[key] !== base[key]) {
      (cleaned as Record<string, unknown>)[key] = merged[key];
    }
  }
  const next = { ...overrides };
  if (Object.keys(cleaned).length === 0) {
    delete next[base.id];
  } else {
    next[base.id] = cleaned;
  }
  return next;
}
