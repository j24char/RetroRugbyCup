// PRD 11.4 (3): World Cup nation select — 24 nations with colour swatch, rating and pool.
import { useState } from "react";
import { StyleSheet, View } from "react-native";
import { NationBadge } from "../components/NationBadge";
import { NationGrid } from "../components/NationGrid";
import { PixelButton } from "../components/PixelButton";
import { PixelText } from "../components/PixelText";
import { ScreenFrame } from "../components/ScreenFrame";
import { nationByCode } from "../data/nations";
import { COLORS } from "../theme";

export interface NationSelectProps {
  onConfirm: (nationCode: string) => void;
  onViewSquad: (nationCode: string) => void;
  onBack: () => void;
}

export default function NationSelectScreen({
  onConfirm,
  onViewSquad,
  onBack,
}: NationSelectProps) {
  const [code, setCode] = useState<string | null>(null);
  const nation = code ? nationByCode(code) : null;
  return (
    <ScreenFrame title="CHOOSE YOUR NATION" onBack={onBack}>
      <NationGrid
        selectedCode={code ?? undefined}
        onSelect={(picked) => setCode(picked.code)}
      />
      <View style={styles.footer}>
        {nation ? (
          <View style={styles.choice}>
            <NationBadge nation={nation} size={24} />
            <PixelText>
              {nation.name.toUpperCase()} POOL {nation.pool} RATING{" "}
              {nation.rating}
            </PixelText>
          </View>
        ) : (
          <PixelText size="small" color={COLORS.muted}>
            TAP A NATION. YOU PLAY EVERY MATCH THEY PLAY.
          </PixelText>
        )}
        <View style={styles.buttons}>
          <PixelButton
            label="VIEW SQUAD"
            small
            disabled={!nation}
            onPress={() => code && onViewSquad(code)}
          />
          <PixelButton
            label="START WORLD CUP"
            disabled={!nation}
            onPress={() => code && onConfirm(code)}
          />
        </View>
      </View>
    </ScreenFrame>
  );
}

const styles = StyleSheet.create({
  footer: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "space-between",
    gap: 12,
  },
  choice: { flexDirection: "row", alignItems: "center", gap: 10, flex: 1 },
  buttons: { flexDirection: "row", gap: 10, alignItems: "center" },
});
