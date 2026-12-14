// PRD 11.4 (1): the main menu. Continue is available when a saved game exists.
import { Image, StyleSheet, View } from "react-native";
import { PixelButton } from "../components/PixelButton";
import { PixelText } from "../components/PixelText";
import { nationByCode } from "../data/nations";
import type { SavedGame } from "../state/save";
import { COLORS } from "../theme";

// eslint-disable-next-line @typescript-eslint/no-require-imports
const TITLE_IMAGE = require("../../assets/TitleScreen.png");

export function savedGameLabel(game: SavedGame | null): string {
  if (!game) {
    return "NO SAVED GAME";
  }
  if (game.mode === "world_cup" && game.worldCup) {
    return `WORLD CUP: ${nationByCode(game.worldCup.nationCode).name.toUpperCase()}`;
  }
  if (game.exhibition) {
    const { homeCode, awayCode } = game.exhibition;
    return `EXHIBITION: ${homeCode} V ${awayCode}`;
  }
  return "NO SAVED GAME";
}

export interface MainMenuProps {
  savedGame: SavedGame | null;
  onContinue: () => void;
  onNewGame: () => void;
  onTeams: () => void;
  onStats: () => void;
  onSettings: () => void;
}

export default function MainMenuScreen({
  savedGame,
  onContinue,
  onNewGame,
  onTeams,
  onStats,
  onSettings,
}: MainMenuProps) {
  return (
    <View style={styles.screen}>
      <View style={styles.left}>
        <Image source={TITLE_IMAGE} style={styles.image} resizeMode="contain" />
      </View>
      <View style={styles.menu}>
        <PixelButton
          label="CONTINUE"
          onPress={onContinue}
          disabled={!savedGame}
        />
        <PixelText size="small" color={COLORS.muted} style={styles.saveLabel}>
          {savedGameLabel(savedGame)}
        </PixelText>
        <PixelButton label="NEW GAME" onPress={onNewGame} />
        <PixelButton label="TEAMS" onPress={onTeams} />
        <PixelButton label="STATS" onPress={onStats} />
        <PixelButton label="SETTINGS" onPress={onSettings} />
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: {
    flex: 1,
    flexDirection: "row",
    backgroundColor: COLORS.background,
    padding: 16,
  },
  left: { flex: 1, alignItems: "center", justifyContent: "center" },
  image: { width: "100%", height: "100%" },
  menu: { flex: 1, justifyContent: "center", gap: 10, paddingHorizontal: 24 },
  saveLabel: { textAlign: "center", marginTop: -4 },
});
