// RetroRugbyCup app shell: title screen, menus, saves and menu music, around the match view.
import { useCallback, useEffect, useMemo, useReducer, useState } from "react";
import { BackHandler, StyleSheet, View } from "react-native";
import { StatusBar } from "expo-status-bar";
import * as ScreenOrientation from "expo-screen-orientation";
import { useFonts } from "expo-font";
import { PressStart2P_400Regular } from "@expo-google-fonts/press-start-2p";
import { useMenuMusic } from "./src/audio/useMenuMusic";
import {
  DEFAULT_EXHIBITION,
  buildExhibitionConfig,
  type ExhibitionSetup,
} from "./src/data/matchConfig";
import {
  INITIAL_STACK,
  currentRoute,
  musicWanted,
  navReducer,
  type Route,
} from "./src/state/navigation";
import {
  createMemoryStore,
  loadGame,
  loadSettings,
  newExhibitionGame,
  newWorldCupGame,
  saveGame,
  saveSettings,
  type KeyValueStore,
  type SavedGame,
  type Settings,
} from "./src/state/save";
import { openSqliteStore } from "./src/state/sqliteStore";
import { FONT_FAMILY, COLORS } from "./src/theme";
import ExhibitionSetupScreen from "./src/screens/ExhibitionSetupScreen";
import MainMenuScreen from "./src/screens/MainMenuScreen";
import MatchScreen from "./src/screens/MatchScreen";
import NationSelectScreen from "./src/screens/NationSelectScreen";
import NewGameScreen from "./src/screens/NewGameScreen";
import RosterScreen from "./src/screens/RosterScreen";
import SettingsScreen from "./src/screens/SettingsScreen";
import StatsScreen from "./src/screens/StatsScreen";
import TeamsScreen from "./src/screens/TeamsScreen";
import TitleScreen from "./src/screens/TitleScreen";
import WorldCupHubScreen from "./src/screens/WorldCupHubScreen";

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

export default function App() {
  const [fontsLoaded] = useFonts({ [FONT_FAMILY]: PressStart2P_400Regular });
  const store = useMemo(openStore, []);
  const [stack, dispatch] = useReducer(navReducer, INITIAL_STACK);
  const [savedGame, setSavedGame] = useState<SavedGame | null>(() =>
    loadGame(store),
  );
  const [settings, setSettings] = useState<Settings>(() => loadSettings(store));
  const route = currentRoute(stack);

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
  const toMenu = useCallback(
    (then?: Route) =>
      dispatch({
        type: "reset",
        routes: then ? [{ name: "menu" }, then] : [{ name: "menu" }],
      }),
    [],
  );

  useEffect(() => {
    const subscription = BackHandler.addEventListener(
      "hardwareBackPress",
      () => {
        if (route.name === "title" || route.name === "menu") {
          return false; // let Android close the app
        }
        dispatch({ type: "back" });
        return true;
      },
    );
    return () => subscription.remove();
  }, [route.name]);

  const store_ = (game: Parameters<typeof saveGame>[1]) =>
    setSavedGame(saveGame(store, game));

  const startExhibition = (setup: ExhibitionSetup) => {
    store_(newExhibitionGame(setup));
    push({ name: "match", config: buildExhibitionConfig(setup, newSeed()) });
  };

  const continueGame = () => {
    if (savedGame?.mode === "world_cup") {
      toMenu({ name: "worldCupHub" });
    } else if (savedGame?.mode === "exhibition") {
      toMenu({ name: "exhibition" });
    }
  };

  if (!fontsLoaded) {
    return <View style={styles.loading} />;
  }

  const renderRoute = () => {
    switch (route.name) {
      case "title":
        return <TitleScreen onStart={() => toMenu()} />;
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
            initial={
              savedGame?.mode === "exhibition" && savedGame.exhibition
                ? savedGame.exhibition
                : DEFAULT_EXHIBITION
            }
            onKickOff={startExhibition}
            onBack={back}
          />
        );
      case "nationSelect":
        return (
          <NationSelectScreen
            onConfirm={(nationCode) => {
              store_(newWorldCupGame(nationCode, newSeed()));
              toMenu({ name: "worldCupHub" });
            }}
            onViewSquad={(nationCode) => push({ name: "roster", nationCode })}
            onBack={back}
          />
        );
      case "worldCupHub":
        return savedGame?.worldCup ? (
          <WorldCupHubScreen
            progress={savedGame.worldCup}
            onViewSquad={(nationCode) => push({ name: "roster", nationCode })}
            onMainMenu={() => toMenu()}
          />
        ) : (
          <MainMenuFallback onMenu={() => toMenu()} />
        );
      case "teams":
        return (
          <TeamsScreen
            onOpen={(nationCode) => push({ name: "roster", nationCode })}
            onBack={back}
          />
        );
      case "roster":
        return <RosterScreen nationCode={route.nationCode} onBack={back} />;
      case "stats":
        return <StatsScreen history={[]} onBack={back} />;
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
      case "match":
        return <MatchScreen config={route.config} onQuit={back} />;
    }
  };

  return (
    <View style={styles.app}>
      {renderRoute()}
      <StatusBar hidden />
    </View>
  );
}

function MainMenuFallback({ onMenu }: { onMenu: () => void }) {
  useEffect(onMenu, [onMenu]);
  return null;
}

const styles = StyleSheet.create({
  app: { flex: 1, backgroundColor: COLORS.background },
  loading: { flex: 1, backgroundColor: COLORS.background },
});
