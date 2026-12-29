// RetroRugbyCup app shell: title, menus, World Cup (M9), exhibition, saves and menu music,
// around the match (the Godot web export on Android, ADR 0001).
import { useCallback, useEffect, useMemo, useReducer, useState } from "react";
import { BackHandler, StyleSheet, View } from "react-native";
import { StatusBar } from "expo-status-bar";
import * as ScreenOrientation from "expo-screen-orientation";
import { useFonts } from "expo-font";
import { PressStart2P_400Regular } from "@expo-google-fonts/press-start-2p";
import { useMenuMusic } from "./src/audio/useMenuMusic";
import {
  DEFAULT_EXHIBITION,
  buildExhibitionMatch,
  type ExhibitionSetup,
} from "./src/data/matchConfig";
import { nationByCode } from "./src/data/nations";
import {
  setOverride,
  withOverrides,
  type Overrides,
} from "./src/data/overrides";
import { generateSquad } from "./src/data/squads";
import {
  INITIAL_STACK,
  currentRoute,
  musicWanted,
  navReducer,
  type MatchKind,
  type Route,
} from "./src/state/navigation";
import {
  createMemoryStore,
  loadCareer,
  loadGame,
  loadHistory,
  loadOverrides,
  loadSettings,
  newExhibitionGame,
  newWorldCupGame,
  saveCareer,
  saveGame,
  saveHistory,
  saveOverrides,
  saveSettings,
  worldCupGame,
  type KeyValueStore,
  type SavedGame,
  type Settings,
} from "./src/state/save";
import { openSqliteStore } from "./src/state/sqliteStore";
import {
  addToHistory,
  addToTotals,
  buildMatchRecord,
  type MatchRecord,
  type PlayerTotals,
} from "./src/state/stats";
import { checkLineup, defaultLineup } from "./src/tournament/lineup";
import {
  applyUserResult,
  isComplete,
  nextUserFixture,
  simulateRest,
  simulateUntilUserMatch,
} from "./src/tournament/tournament";
import type { Lineup, Tournament } from "./src/tournament/types";
import { buildWorldCupMatch } from "./src/tournament/worldCupMatch";
import type { MatchConfig, MatchResult } from "./src/types/bridge";
import { COLORS, FONT_FAMILY } from "./src/theme";
import BracketScreen from "./src/screens/BracketScreen";
import ExhibitionSetupScreen from "./src/screens/ExhibitionSetupScreen";
import LineupScreen from "./src/screens/LineupScreen";
import MainMenuScreen from "./src/screens/MainMenuScreen";
import MatchScreen from "./src/screens/MatchScreen";
import NationSelectScreen from "./src/screens/NationSelectScreen";
import NewGameScreen from "./src/screens/NewGameScreen";
import PlayerEditorScreen from "./src/screens/PlayerEditorScreen";
import PoolTablesScreen from "./src/screens/PoolTablesScreen";
import PostMatchScreen from "./src/screens/PostMatchScreen";
import PreMatchScreen from "./src/screens/PreMatchScreen";
import RosterScreen from "./src/screens/RosterScreen";
import SettingsScreen from "./src/screens/SettingsScreen";
import StatsScreen from "./src/screens/StatsScreen";
import TeamsScreen from "./src/screens/TeamsScreen";
import TitleScreen from "./src/screens/TitleScreen";
import WorldCupHubScreen, {
  fixtureLabel,
  userFinish,
} from "./src/screens/WorldCupHubScreen";

function openStore(): KeyValueStore {
  try {
    return openSqliteStore();
  } catch (error) {
    // Never block the menus on storage: fall back to an in-memory store for this session.
    console.warn("Saving is unavailable this session", error);
    return createMemoryStore();
  }
}

const newSeed = () => Math.floor(Math.random() * 2147483647);

export function tournamentId(tournament: Tournament): string {
  return `${tournament.userNation}-${tournament.startedAt}`;
}

function squadPlayers(nationCode: string, overrides: Overrides) {
  return withOverrides(
    generateSquad(nationByCode(nationCode)).players,
    overrides,
  );
}

export default function App() {
  const [fontsLoaded] = useFonts({ [FONT_FAMILY]: PressStart2P_400Regular });
  const store = useMemo(openStore, []);
  const [stack, dispatch] = useReducer(navReducer, INITIAL_STACK);
  const [savedGame, setSavedGame] = useState<SavedGame | null>(() =>
    loadGame(store),
  );
  const [settings, setSettings] = useState<Settings>(() => loadSettings(store));
  const [overrides, setOverrides] = useState<Overrides>(() =>
    loadOverrides(store),
  );
  const [history, setHistory] = useState<MatchRecord[]>(() =>
    loadHistory(store),
  );
  const [career, setCareer] = useState<Record<string, PlayerTotals>>(() =>
    loadCareer(store),
  );
  const [exhibition, setExhibition] = useState<ExhibitionSetup>(
    () => savedGame?.exhibition ?? DEFAULT_EXHIBITION,
  );
  const [exhibitionLineup, setExhibitionLineup] = useState<Lineup | null>(null);
  const route = currentRoute(stack);
  const tournament =
    savedGame?.mode === "world_cup" ? savedGame.worldCup : undefined;

  useMenuMusic(musicWanted(route, settings.musicOn));

  useEffect(() => {
    void ScreenOrientation.lockAsync(
      ScreenOrientation.OrientationLock.LANDSCAPE,
    );
  }, []);

  const push = useCallback(
    (next: Route) => dispatch({ type: "push", route: next }),
    [],
  );
  const back = useCallback(() => dispatch({ type: "back" }), []);
  const reset = useCallback(
    (routes: Route[]) =>
      dispatch({ type: "reset", routes: [{ name: "menu" }, ...routes] }),
    [],
  );

  useEffect(() => {
    const subscription = BackHandler.addEventListener(
      "hardwareBackPress",
      () => {
        if (route.name === "title" || route.name === "menu") {
          return false; // let Android close the app
        }
        if (route.name === "match") {
          return true; // QUIT is the way out of a match
        }
        dispatch({ type: "back" });
        return true;
      },
    );
    return () => subscription.remove();
  }, [route.name]);

  const storeGame = (game: Parameters<typeof saveGame>[1]) =>
    setSavedGame(saveGame(store, game));
  const storeTournament = (next: Tournament) => storeGame(worldCupGame(next));

  const updateOverrides = (next: Overrides) => {
    saveOverrides(store, next);
    setOverrides(next);
  };

  /** Plays the other matches up to the user's next one, then shows the hub. */
  const openHub = (current: Tournament, then: Route[] = []) => {
    const ready = simulateUntilUserMatch(current);
    storeTournament(ready);
    reset([{ name: "worldCupHub" }, ...then]);
  };

  const continueGame = () => {
    if (tournament) {
      openHub(tournament);
    } else if (savedGame?.mode === "exhibition") {
      reset([{ name: "exhibition" }]);
    }
  };

  const startExhibitionPreMatch = (setup: ExhibitionSetup) => {
    setExhibition(setup);
    storeGame(newExhibitionGame(setup));
    const userCode =
      setup.userSide === "home" ? setup.homeCode : setup.awayCode;
    setExhibitionLineup((current) =>
      current && current.starters[0].startsWith(`${userCode}-`)
        ? current
        : defaultLineup(userCode),
    );
    push({ name: "preMatch", kind: "exhibition" });
  };

  const kickOff = (kind: MatchKind) => {
    if (kind === "exhibition") {
      const userCode =
        exhibition.userSide === "home"
          ? exhibition.homeCode
          : exhibition.awayCode;
      const built = buildExhibitionMatch(
        exhibition,
        newSeed(),
        exhibitionLineup ?? defaultLineup(userCode),
        overrides,
      );
      push({ name: "match", kind, config: built.config, idMap: built.idMap });
      return;
    }
    if (!tournament) {
      return;
    }
    const fixture = nextUserFixture(tournament);
    if (!fixture) {
      return;
    }
    const built = buildWorldCupMatch(tournament, fixture, overrides, newSeed());
    push({
      name: "match",
      kind,
      config: built.config,
      idMap: built.idMap,
      fixtureId: fixture.id,
    });
  };

  /** TRN-08: a finished match goes into the history, the career totals and the tournament. */
  const onFullTime = (
    kind: MatchKind,
    config: MatchConfig,
    idMap: Record<string, string>,
    result: MatchResult,
    fixtureId?: string,
  ) => {
    const record = buildMatchRecord(config, result, {
      id: `${Date.now()}`,
      playedAt: new Date().toISOString(),
      tournamentId:
        kind === "worldCup" && tournament
          ? tournamentId(tournament)
          : undefined,
      idMap,
    });
    const nextHistory = addToHistory(history, record);
    const nextCareer = addToTotals(career, record);
    saveHistory(store, nextHistory);
    saveCareer(store, nextCareer);
    setHistory(nextHistory);
    setCareer(nextCareer);
    if (kind === "worldCup" && tournament && fixtureId) {
      const updated = simulateUntilUserMatch(
        applyUserResult(tournament, fixtureId, result, idMap),
      );
      storeTournament(updated);
      const headline =
        isComplete(updated) || !nextUserFixture(updated)
          ? userFinish(updated)
          : "";
      reset([
        { name: "worldCupHub" },
        { name: "postMatch", kind, record, headline },
      ]);
    } else {
      reset([{ name: "exhibition" }, { name: "postMatch", kind, record }]);
    }
  };

  if (!fontsLoaded) {
    return <View style={styles.loading} />;
  }

  const renderRoute = () => {
    switch (route.name) {
      case "title":
        return <TitleScreen onStart={() => reset([])} />;
      case "menu":
        return (
          <MainMenuScreen
            savedGame={savedGame}
            onContinue={continueGame}
            onNewGame={() => push({ name: "newGame" })}
            onTeams={() => push({ name: "teams" })}
            onStats={() => push({ name: "stats" })}
            onSettings={() => push({ name: "settings" })}
          />
        );
      case "newGame":
        return (
          <NewGameScreen
            hasSave={savedGame !== null}
            onExhibition={() => push({ name: "exhibition" })}
            onWorldCup={() => push({ name: "nationSelect" })}
            onBack={back}
          />
        );
      case "exhibition":
        return (
          <ExhibitionSetupScreen
            initial={exhibition}
            onKickOff={startExhibitionPreMatch}
            onBack={back}
          />
        );
      case "nationSelect":
        return (
          <NationSelectScreen
            onConfirm={(nationCode) =>
              openHub(newWorldCupGame(nationCode, newSeed()).worldCup!)
            }
            onViewSquad={(nationCode) => push({ name: "roster", nationCode })}
            onBack={back}
          />
        );
      case "worldCupHub":
        return tournament ? (
          <WorldCupHubScreen
            tournament={tournament}
            onPlay={() => push({ name: "preMatch", kind: "worldCup" })}
            onLineup={() => push({ name: "lineup", kind: "worldCup" })}
            onPools={() => push({ name: "pools" })}
            onBracket={() => push({ name: "bracket" })}
            onSimRest={() => storeTournament(simulateRest(tournament))}
            onNewTournament={() => push({ name: "nationSelect" })}
            onMainMenu={() => reset([])}
          />
        ) : (
          <MenuFallback onMenu={() => reset([])} />
        );
      case "pools":
        return tournament ? (
          <PoolTablesScreen tournament={tournament} onBack={back} />
        ) : (
          <MenuFallback onMenu={() => reset([])} />
        );
      case "bracket":
        return tournament ? (
          <BracketScreen tournament={tournament} onBack={back} />
        ) : (
          <MenuFallback onMenu={() => reset([])} />
        );
      case "lineup": {
        const worldCup = route.kind === "worldCup";
        const userCode = worldCup
          ? tournament?.userNation
          : exhibition.userSide === "home"
            ? exhibition.homeCode
            : exhibition.awayCode;
        const lineup = worldCup
          ? tournament?.lineup
          : (exhibitionLineup ??
            (userCode ? defaultLineup(userCode) : undefined));
        if (!userCode || !lineup) {
          return <MenuFallback onMenu={() => reset([])} />;
        }
        return (
          <LineupScreen
            title={`${nationByCode(userCode).name.toUpperCase()} LINEUP`}
            players={squadPlayers(userCode, overrides)}
            lineup={lineup}
            condition={worldCup ? tournament?.condition : undefined}
            onChange={(next) =>
              worldCup && tournament
                ? storeTournament({ ...tournament, lineup: next })
                : setExhibitionLineup(next)
            }
            onEdit={(playerId) => push({ name: "editPlayer", playerId })}
            onBack={back}
          />
        );
      }
      case "editPlayer": {
        const nationCode = route.playerId.split("-")[0];
        const base = generateSquad(nationByCode(nationCode)).players.find(
          (player) => player.id === route.playerId,
        )!;
        return (
          <PlayerEditorScreen
            player={squadPlayers(nationCode, overrides).find(
              (player) => player.id === route.playerId,
            )!}
            onSave={(change) => {
              updateOverrides(setOverride(overrides, base, change));
              back();
            }}
            onReset={() => {
              const next = { ...overrides };
              delete next[base.id];
              updateOverrides(next);
              back();
            }}
            onBack={back}
          />
        );
      }
      case "preMatch": {
        if (route.kind === "worldCup") {
          const fixture = tournament ? nextUserFixture(tournament) : undefined;
          if (!tournament || !fixture) {
            return <MenuFallback onMenu={() => reset([])} />;
          }
          const players = squadPlayers(tournament.userNation, overrides);
          const checked = checkLineup(
            tournament.lineup,
            tournament.condition,
            players,
          );
          return (
            <PreMatchScreen
              title="WORLD CUP"
              stageLabel={fixtureLabel(fixture)}
              homeCode={fixture.home}
              awayCode={fixture.away}
              userCode={tournament.userNation}
              players={players}
              lineup={checked.lineup}
              warnings={checked.warnings}
              halfLengthSeconds={tournament.halfLengthSeconds}
              difficulty={tournament.difficulty}
              onSettings={(halfLengthSeconds, difficulty) =>
                storeTournament({
                  ...tournament,
                  halfLengthSeconds,
                  difficulty,
                })
              }
              onLineup={() => push({ name: "lineup", kind: "worldCup" })}
              onKickOff={() => kickOff("worldCup")}
              onBack={back}
            />
          );
        }
        const userCode =
          exhibition.userSide === "home"
            ? exhibition.homeCode
            : exhibition.awayCode;
        return (
          <PreMatchScreen
            title="EXHIBITION"
            stageLabel="FRIENDLY"
            homeCode={exhibition.homeCode}
            awayCode={exhibition.awayCode}
            userCode={userCode}
            players={squadPlayers(userCode, overrides)}
            lineup={exhibitionLineup ?? defaultLineup(userCode)}
            warnings={[]}
            halfLengthSeconds={exhibition.halfLengthSeconds}
            difficulty={exhibition.difficulty}
            onSettings={(halfLengthSeconds, difficulty) =>
              setExhibition({ ...exhibition, halfLengthSeconds, difficulty })
            }
            onLineup={() => push({ name: "lineup", kind: "exhibition" })}
            onKickOff={() => kickOff("exhibition")}
            onBack={back}
          />
        );
      }
      case "match":
        return (
          <MatchScreen
            config={route.config}
            onFullTime={(result) =>
              onFullTime(
                route.kind,
                route.config,
                route.idMap,
                result,
                route.fixtureId,
              )
            }
            onQuit={back}
          />
        );
      case "postMatch":
        return (
          <PostMatchScreen
            record={route.record}
            headline={route.headline}
            onContinue={back}
            onRematch={
              route.kind === "exhibition"
                ? () => kickOff("exhibition")
                : undefined
            }
          />
        );
      case "teams":
        return (
          <TeamsScreen
            onOpen={(nationCode) => push({ name: "roster", nationCode })}
            onBack={back}
          />
        );
      case "roster":
        return (
          <RosterScreen
            nationCode={route.nationCode}
            overrides={overrides}
            onEdit={(playerId) => push({ name: "editPlayer", playerId })}
            onBack={back}
          />
        );
      case "stats":
        return <StatsScreen history={history} career={career} onBack={back} />;
      case "settings":
        return (
          <SettingsScreen
            settings={settings}
            onChange={(next) => {
              saveSettings(store, next);
              setSettings(next);
            }}
            onBack={back}
          />
        );
    }
  };

  return (
    <View style={styles.app}>
      {renderRoute()}
      <StatusBar hidden />
    </View>
  );
}

function MenuFallback({ onMenu }: { onMenu: () => void }) {
  useEffect(onMenu, [onMenu]);
  return null;
}

const styles = StyleSheet.create({
  app: { flex: 1, backgroundColor: COLORS.background },
  loading: { flex: 1, backgroundColor: COLORS.background },
});
