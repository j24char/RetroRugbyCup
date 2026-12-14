// PRD 11.6: local saves. The data lives in a key-value table (expo-sqlite on device; an
// in-memory store in tests). This first slice keeps settings and the current game so the main
// menu can offer Continue; tournament progress, lineups and stats join it in M9.
import {
  DEFAULT_EXHIBITION,
  isValidSetup,
  type ExhibitionSetup,
} from "../data/matchConfig";
import { NATIONS } from "../data/nations";

export const SAVE_VERSION = 1;
export const GAME_KEY = "game";
export const SETTINGS_KEY = "settings";

export interface KeyValueStore {
  get(key: string): string | null;
  set(key: string, value: string): void;
  remove(key: string): void;
}

export interface Settings {
  musicOn: boolean;
}

export const DEFAULT_SETTINGS: Settings = { musicOn: true };

export interface WorldCupProgress {
  nationCode: string;
  seed: number;
  startedAt: string;
}

export interface SavedGame {
  version: number;
  mode: "exhibition" | "world_cup";
  updatedAt: string;
  exhibition?: ExhibitionSetup;
  worldCup?: WorldCupProgress;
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
  const value = parse(store.get(GAME_KEY)) as SavedGame | null;
  if (!value || value.version !== SAVE_VERSION) {
    return null;
  }
  if (value.mode === "world_cup") {
    return value.worldCup && knownNation(value.worldCup.nationCode)
      ? value
      : null;
  }
  if (value.mode === "exhibition") {
    const setup = value.exhibition;
    return setup &&
      knownNation(setup.homeCode) &&
      knownNation(setup.awayCode) &&
      isValidSetup(setup)
      ? value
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
    worldCup: { nationCode, seed, startedAt: now.toISOString() },
  };
}
