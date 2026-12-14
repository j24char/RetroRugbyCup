// New game: pick a mode (PRD 11.1).
import { StyleSheet, View } from "react-native";
import { PixelButton } from "../components/PixelButton";
import { PixelText } from "../components/PixelText";
import { ScreenFrame } from "../components/ScreenFrame";
import { COLORS } from "../theme";

export interface NewGameProps {
  hasSave: boolean;
  onExhibition: () => void;
  onWorldCup: () => void;
  onBack: () => void;
}

export default function NewGameScreen({
  hasSave,
  onExhibition,
  onWorldCup,
  onBack,
}: NewGameProps) {
  return (
    <ScreenFrame title="NEW GAME" onBack={onBack}>
      <View style={styles.row}>
        <View style={styles.option}>
          <PixelButton label="EXHIBITION" onPress={onExhibition} />
          <PixelText size="small" color={COLORS.muted} style={styles.caption}>
            ONE MATCH. PICK ANY TWO NATIONS, HALF LENGTH AND DIFFICULTY.
          </PixelText>
        </View>
        <View style={styles.option}>
          <PixelButton label="WORLD CUP" onPress={onWorldCup} />
          <PixelText size="small" color={COLORS.muted} style={styles.caption}>
            LEAD ONE NATION THROUGH 6 POOLS AND THE KNOCKOUTS.
          </PixelText>
        </View>
      </View>
      {hasSave && (
        <PixelText size="small" color={COLORS.danger} style={styles.caption}>
          STARTING A NEW GAME REPLACES YOUR SAVED GAME.
        </PixelText>
      )}
    </ScreenFrame>
  );
}

const styles = StyleSheet.create({
  row: { flexDirection: "row", gap: 24, marginTop: 24 },
  option: { flex: 1, gap: 12 },
  caption: { textAlign: "center" },
});
