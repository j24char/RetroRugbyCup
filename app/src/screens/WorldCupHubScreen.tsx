// PRD 11.4 (5): the tournament hub. This first version shows your nation and its pool;
// fixtures, standings, the simulator and Play Match arrive with the M9 tournament logic.
import { StyleSheet, View } from "react-native";
import { NationBadge } from "../components/NationBadge";
import { PixelButton } from "../components/PixelButton";
import { PixelText } from "../components/PixelText";
import { ScreenFrame } from "../components/ScreenFrame";
import { nationByCode, nationsInPool } from "../data/nations";
import type { WorldCupProgress } from "../state/save";
import { COLORS } from "../theme";

export interface WorldCupHubProps {
  progress: WorldCupProgress;
  onViewSquad: (nationCode: string) => void;
  onMainMenu: () => void;
}

export default function WorldCupHubScreen({
  progress,
  onViewSquad,
  onMainMenu,
}: WorldCupHubProps) {
  const nation = nationByCode(progress.nationCode);
  const pool = nationsInPool(nation.pool);
  return (
    <ScreenFrame title="WORLD CUP" onBack={onMainMenu}>
      <View style={styles.header}>
        <NationBadge nation={nation} size={32} />
        <PixelText size="heading">{nation.name.toUpperCase()}</PixelText>
      </View>
      <View style={styles.table}>
        <PixelText color={COLORS.accent}>POOL {nation.pool}</PixelText>
        {pool.map((member) => (
          <View key={member.code} style={styles.row}>
            <NationBadge nation={member} />
            <PixelText
              color={member.code === nation.code ? COLORS.accent : COLORS.text}
              style={styles.name}
            >
              {member.name.toUpperCase()}
            </PixelText>
            <PixelText color={COLORS.muted}>{member.rating}</PixelText>
          </View>
        ))}
      </View>
      <PixelText size="small" color={COLORS.muted}>
        FIXTURES, STANDINGS AND PLAY MATCH ARRIVE WITH THE TOURNAMENT UPDATE.
      </PixelText>
      <View style={styles.buttons}>
        <PixelButton
          label="VIEW SQUAD"
          onPress={() => onViewSquad(nation.code)}
        />
        <PixelButton label="MAIN MENU" onPress={onMainMenu} />
      </View>
    </ScreenFrame>
  );
}

const styles = StyleSheet.create({
  header: { flexDirection: "row", alignItems: "center", gap: 12 },
  table: {
    gap: 8,
    padding: 12,
    borderWidth: 2,
    borderColor: COLORS.panelBorder,
    backgroundColor: COLORS.panel,
  },
  row: { flexDirection: "row", alignItems: "center", gap: 10 },
  name: { flex: 1 },
  buttons: { flexDirection: "row", gap: 12 },
});
