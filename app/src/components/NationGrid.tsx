// The 24 nations laid out by pool: six columns of four (PRD 11.4 (3)).
import { Pressable, StyleSheet, View } from "react-native";
import { POOLS, nationsInPool, type Nation } from "../data/nations";
import { COLORS } from "../theme";
import { NationBadge } from "./NationBadge";
import { PixelText } from "./PixelText";

export interface NationGridProps {
  selectedCode?: string;
  onSelect: (nation: Nation) => void;
  showRating?: boolean;
}

export function NationGrid({
  selectedCode,
  onSelect,
  showRating = true,
}: NationGridProps) {
  return (
    <View style={styles.grid}>
      {POOLS.map((pool) => (
        <View key={pool} style={styles.column}>
          <PixelText size="small" color={COLORS.accent} style={styles.pool}>
            POOL {pool}
          </PixelText>
          {nationsInPool(pool).map((nation) => {
            const selected = nation.code === selectedCode;
            return (
              <Pressable
                key={nation.code}
                accessibilityRole="button"
                accessibilityState={{ selected }}
                accessibilityLabel={nation.name}
                onPress={() => onSelect(nation)}
                style={[styles.cell, selected && styles.selected]}
              >
                <NationBadge nation={nation} />
                <View style={styles.cellText}>
                  <PixelText
                    size="small"
                    color={selected ? COLORS.background : COLORS.text}
                  >
                    {nation.code}
                  </PixelText>
                  {showRating && (
                    <PixelText
                      size="small"
                      color={selected ? COLORS.background : COLORS.muted}
                    >
                      {nation.rating}
                    </PixelText>
                  )}
                </View>
              </Pressable>
            );
          })}
        </View>
      ))}
    </View>
  );
}

const styles = StyleSheet.create({
  grid: { flexDirection: "row", gap: 8 },
  column: { flex: 1, gap: 6 },
  pool: { textAlign: "center" },
  cell: {
    flexDirection: "row",
    alignItems: "center",
    gap: 6,
    padding: 6,
    borderWidth: 2,
    borderColor: COLORS.panelBorder,
    backgroundColor: COLORS.panel,
  },
  selected: { backgroundColor: COLORS.accent },
  cellText: { flex: 1, flexDirection: "row", justifyContent: "space-between" },
});
