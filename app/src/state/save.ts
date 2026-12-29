// PRD 11.6: local saves. The data lives in a key-value table (expo-sqlite on device; an
// in-memory store in tests). This first slice keeps settings and the current game so the main
// menu can offer Continue; tournament progress, lineups and stats join it in M9.
import {
  DEFAULT_EXHIBITION,
  isValidSetup,
  type ExhibitionSetup,
} from "../data/matchConfig";
import { NATIONS } from "../data/nations";
import type { Overrides } from "../data/overrides";
import { createTournament } from "../tournament/tournament";
import type { Tournament } from "../tournament/types";
import type { MatchRecord, PlayerTotals } from "./stats";

/** v2 (M9): the World Cup save holds the whole tournament. v1 saves are upgraded on load. */
export const SAVE_VERSION = 2;
export const GAME_KEY = "game";
export const SETTINGS_KEY = "settings";
export const OVERRIDES_KEY = "overrides";
export const HISTORY_KEY = "history";
export const CAREER_KEY = "career";

export interface KeyValueStore {
  get(key: string): string | null;
  set(key: string, value: string): void;
  remove(key: string): void;
}

export interface Settings {
  musicOn: boolean;
}

export const DEFAULT_SETTINGS: Settings = { musicOn: true };

export interface SavedGame {
  version: number;
  mode: "exhibition" | "world_cup";
  updatedAt: string;
  exhibition?: ExhibitionSetup;
  worldCup?: Tournament;
}

export function createMemoryStore(
  initial: Record<string, string> = {},
): KeyValueStore {
  const data = new Map(Object.entries(initial));
  return {
    get: (key) => data.get(key) ?? null,
    set: (key, value) => {
      data.set(key, value);
    },
    remove: (key) => {
      data.delete(key);
    },
  };
}

function parse(text: string | null): unknown {
  if (text === null) {
    return null;
  }
  try {
    return JSON.parse(text);
  } catch {
    return null;
  }
}

const knownNation = (code: unknown) =>
  typeof code === "string" && NATIONS.some((nation) => nation.code === code);

/** Returns the saved game, or null when there is none or it cannot be read. */
export function loadGame(store: KeyValueStore): SavedGame | null {
  const value = parse(store.get(GAME_KEY)) as
    (SavedGame & { worldCup?: unknown }) | null;
  if (!value || (value.version !== SAVE_VERSION && value.version !== 1)) {
    return null;
  }
  if (value.mode === "world_cup") {
    const worldCup = value.worldCup as Partial<Tournament> & {
      nationCode?: string;
      seed?: number;
      startedAt?: string;
    };
    if (value.version === 1) {
      // v1 kept only the chosen nation and seed: start that tournament now.
      if (!worldCup || !knownNation(worldCup.nationCode)) {
        return null;
      }
      const startedAt = worldCup.startedAt
        ? new Date(worldCup.startedAt)
        : new Date();
      return {
        ...value,
        version: SAVE_VERSION,
        worldCup: createTournament(
          worldCup.nationCode as string,
          Number(worldCup.seed ?? 1),
          startedAt,
        ),
      };
    }
    return worldCup &&
      knownNation(worldCup.userNation) &&
      Array.isArray(worldCup.fixtures)
      ? (value as SavedGame)
      : null;
  }
  if (value.mode === "exhibition") {
    const setup = value.exhibition;
    return setup &&
      knownNation(setup.homeCode) &&
      knownNation(setup.awayCode) &&
      isValidSetup(setup)
      ? { ...value, version: SAVE_VERSION }
      : null;
  }
  return null;
}

export function saveGame(
  store: KeyValueStore,
  game: Omit<SavedGame, "version" | "updatedAt">,
  now: Date = new Date(),
): SavedGame {
  const saved: SavedGame = {
    ...game,
    version: SAVE_VERSION,
    updatedAt: now.toISOString(),
  };
  store.set(GAME_KEY, JSON.stringify(saved));
  return saved;
}

export function clearGame(store: KeyValueStore): void {
  store.remove(GAME_KEY);
}

export function loadSettings(store: KeyValueStore): Settings {
  const value = parse(store.get(SETTINGS_KEY)) as Partial<Settings> | null;
  return {
    musicOn:
      typeof value?.musicOn === "boolean"
        ? value.musicOn
        : DEFAULT_SETTINGS.musicOn,
  };
}

export function saveSettings(store: KeyValueStore, settings: Settings): void {
  store.set(SETTINGS_KEY, JSON.stringify(settings));
}

export function newExhibitionGame(
  setup: ExhibitionSetup = DEFAULT_EXHIBITION,
): Omit<SavedGame, "version" | "updatedAt"> {
  return { mode: "exhibition", exhibition: setup };
}

export function newWorldCupGame(
  nationCode: string,
  seed: number,
  now: Date = new Date(),
): Omit<SavedGame, "version" | "updatedAt"> {
  return {
    mode: "world_cup",
    worldCup: createTournament(nationCode, seed, now),
  };
}

export function worldCupGame(
  tournament: Tournament,
): Omit<SavedGame, "version" | "updatedAt"> {
  return { mode: "world_cup", worldCup: tournament };
}

// ---- PLY-04 overrides, match history (last 20) and career totals (PRD 11.6) --------------

function loadObject<T>(store: KeyValueStore, key: string, fallback: T): T {
  const value = parse(store.get(key));
  return value !== null && typeof value === "object" ? (value as T) : fallback;
}

export function loadOverrides(store: KeyValueStore): Overrides {
  return loadObject<Overrides>(store, OVERRIDES_KEY, {});
}

export function saveOverrides(
  store: KeyValueStore,
  overrides: Overrides,
): void {
  store.set(OVERRIDES_KEY, JSON.stringify(overrides));
}

export function loadHistory(store: KeyValueStore): MatchRecord[] {
  const value = loadObject<MatchRecord[]>(store, HISTORY_KEY, []);
  return Array.isArray(value) ? value : [];
}

export function saveHistory(
  store: KeyValueStore,
  history: MatchRecord[],
): void {
  store.set(HISTORY_KEY, JSON.stringify(history));
}

export function loadCareer(store: KeyValueStore): Record<string, PlayerTotals> {
  return loadObject<Record<string, PlayerTotals>>(store, CAREER_KEY, {});
}

export function saveCareer(
  store: KeyValueStore,
  totals: Record<string, PlayerTotals>,
): void {
  store.set(CAREER_KEY, JSON.stringify(totals));
}
