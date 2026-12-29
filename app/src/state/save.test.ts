import { DEFAULT_EXHIBITION } from "../data/matchConfig";
import {
  INITIAL_STACK,
  currentRoute,
  musicWanted,
  navReducer,
} from "./navigation";
import {
  GAME_KEY,
  clearGame,
  createMemoryStore,
  loadGame,
  loadSettings,
  newExhibitionGame,
  newWorldCupGame,
  saveGame,
  saveSettings,
} from "./save";

const NOW = new Date("2026-12-14T12:00:00Z");

test("no save means no Continue", () => {
  expect(loadGame(createMemoryStore())).toBeNull();
});

test("a World Cup game saves and restores", () => {
  const store = createMemoryStore();
  saveGame(store, newWorldCupGame("JPN", 77, NOW), NOW);
  const game = loadGame(store);
  expect(game?.mode).toBe("world_cup");
  // M9: the World Cup save holds the whole tournament.
  expect(game?.worldCup?.userNation).toBe("JPN");
  expect(game?.worldCup?.seed).toBe(77);
  expect(game?.worldCup?.startedAt).toBe(NOW.toISOString());
  expect(game?.worldCup?.fixtures).toHaveLength(36);
  expect(game?.updatedAt).toBe(NOW.toISOString());
});

test("an exhibition game restores its last setup", () => {
  const store = createMemoryStore();
  const setup = {
    ...DEFAULT_EXHIBITION,
    homeCode: "FIJ",
    awayCode: "SAM",
    halfLengthSeconds: 300 as const,
  };
  saveGame(store, newExhibitionGame(setup), NOW);
  expect(loadGame(store)?.exhibition).toEqual(setup);
  clearGame(store);
  expect(loadGame(store)).toBeNull();
});

test("damaged, old or unknown saves are ignored rather than crashing", () => {
  expect(loadGame(createMemoryStore({ [GAME_KEY]: "{not json" }))).toBeNull();
  expect(
    loadGame(
      createMemoryStore({
        [GAME_KEY]: JSON.stringify({ version: 0, mode: "world_cup" }),
      }),
    ),
  ).toBeNull();
  const unknownNation = {
    version: 1,
    mode: "world_cup",
    updatedAt: "",
    worldCup: { nationCode: "XXX", seed: 1, startedAt: "" },
  };
  expect(
    loadGame(createMemoryStore({ [GAME_KEY]: JSON.stringify(unknownNation) })),
  ).toBeNull();
});

test("settings default to music on and persist", () => {
  const store = createMemoryStore();
  expect(loadSettings(store)).toEqual({ musicOn: true });
  saveSettings(store, { musicOn: false });
  expect(loadSettings(store)).toEqual({ musicOn: false });
});

test("navigation: title is the floor, back pops, music stops for a match", () => {
  let stack = navReducer(INITIAL_STACK, {
    type: "reset",
    routes: [{ name: "menu" }],
  });
  stack = navReducer(stack, { type: "push", route: { name: "teams" } });
  stack = navReducer(stack, {
    type: "push",
    route: { name: "roster", nationCode: "NZL" },
  });
  expect(currentRoute(stack)).toEqual({ name: "roster", nationCode: "NZL" });
  stack = navReducer(stack, { type: "back" });
  stack = navReducer(stack, { type: "back" });
  expect(currentRoute(stack).name).toBe("menu");
  expect(navReducer(stack, { type: "back" })).toBe(stack);
  const fromTitle = navReducer(INITIAL_STACK, {
    type: "push",
    route: { name: "menu" },
  });
  expect(navReducer(fromTitle, { type: "back" })).toBe(fromTitle);
  expect(musicWanted({ name: "menu" }, true)).toBe(true);
  expect(musicWanted({ name: "menu" }, false)).toBe(false);
  expect(
    musicWanted(
      { name: "match", kind: "exhibition", config: {} as never, idMap: {} },
      true,
    ),
  ).toBe(false);
});
