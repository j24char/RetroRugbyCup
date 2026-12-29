// PRD 11.4 (6): every pool — P, W, D, L, PF, PA, PD, tries, bonus, points.
import { StyleSheet, View } from "react-native";
import { PixelText } from "../components/PixelText";
import { ScreenFrame } from "../components/ScreenFrame";
import { POOLS } from "../data/nations";
import { poolTable, pointsDifference } from "../tournament/standings";
import type { Tournament } from "../tournament/types";
import { COLORS } from "../theme";

const COLUMNS = ["P", "W", "D", "L", "PF", "PA", "PD", "T", "B", "PTS"];

export default function PoolTablesScreen({
  tournament,
  onBack,
}: {
  tournament: Tournament;
  onBack: () => void;
}) {
  return (
    <ScreenFrame title="POOLS" onBack={onBack}>
      <View style={styles.grid}>
        {POOLS.map((pool) => (
          <View key={pool} style={styles.table}>
            <View style={styles.row}>
              <PixelText size="small" color={COLORS.accent} style={styles.team}>
                POOL {pool}
              </PixelText>
              {COLUMNS.map((label) => (
                <PixelText
                  key={label}
                  size="small"
                  color={COLORS.muted}
                  style={styles.cell}
                >
                  {label}
                </PixelText>
              ))}
            </View>
            {poolTable(pool, tournament.fixtures).map((row) => (
              <View key={row.code} style={styles.row}>
                <PixelText
                  size="small"
                  color={
                    row.code === tournament.userNation
                      ? COLORS.accent
                      : COLORS.text
                  }
                  style={styles.team}
                >
                  {row.code}
                </PixelText>
                {[
                  row.played,
                  row.won,
                  row.drawn,
                  row.lost,
                  row.pointsFor,
                  row.pointsAgainst,
                  pointsDifference(row),
                  row.triesFor,
                  row.bonus,
                  row.points,
                ].map((value, index) => (
                  <PixelText
                    key={COLUMNS[index]}
                    size="small"
                    style={styles.cell}
                  >
                    {value}
                  </PixelText>
                ))}
              </View>
            ))}
          </View>
        ))}
      </View>
    </ScreenFrame>
  );
}

const styles = StyleSheet.create({
  grid: { flexDirection: "row", flexWrap: "wrap", gap: 12 },
  table: {
    width: "48%",
    padding: 8,
    gap: 4,
    borderWidth: 2,
    borderColor: COLORS.panelBorder,
    backgroundColor: COLORS.panel,
  },
  row: { flexDirection: "row", alignItems: "center" },
  team: { width: 64 },
  cell: { flex: 1, textAlign: "right" },
});
