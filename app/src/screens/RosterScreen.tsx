// PRD 11.4 (4): a nation's 23-man squad with every attribute (PLY-05). Tap a player to edit
// his name and look (PLY-04); the user's World Cup lineup has its own screen (SQD-01).
import { useMemo } from "react";
import { FlatList, Pressable, StyleSheet, View } from "react-native";
import { PlayerPortrait } from "../components/PlayerPortrait";
import { withOverrides, type Overrides } from "../data/overrides";
import { NationBadge } from "../components/NationBadge";
import { PixelText } from "../components/PixelText";
import { ScreenFrame } from "../components/ScreenFrame";
import { nationByCode } from "../data/nations";
import {
  POSITION_NAMES,
  STARTERS,
  generateSquad,
  overall,
  type SquadPlayer,
} from "../data/squads";
import { COLORS } from "../theme";

export const ROSTER_COLUMNS: {
  key: keyof SquadPlayer | "ovr";
  label: string;
}[] = [
  { key: "speed", label: "SPD" },
  { key: "agility", label: "AGI" },
  { key: "strength", label: "STR" },
  { key: "tackling", label: "TKL" },
  { key: "passing", label: "PAS" },
  { key: "kicking", label: "KIK" },
  { key: "stamina", label: "STA" },
  { key: "ovr", label: "OVR" },
];

export function positionLabel(player: SquadPlayer): string {
  const name = POSITION_NAMES[player.position] ?? "";
  return player.number > STARTERS
    ? `REP ${name}`.toUpperCase()
    : name.toUpperCase();
}

export default function RosterScreen({
  overrides = {},
  onEdit,
  nationCode,
  onBack,
}: {
  nationCode: string;
  overrides?: Overrides;
  onEdit?: (playerId: string) => void;
  onBack: () => void;
}) {
  const nation = nationByCode(nationCode);
  const squad = useMemo(() => {
    const generated = generateSquad(nation);
    return {
      ...generated,
      players: withOverrides(generated.players, overrides),
    };
  }, [nation, overrides]);
  return (
    <ScreenFrame
      title={nation.name.toUpperCase()}
      onBack={onBack}
      scroll={false}
    >
      <View style={styles.summary}>
        <NationBadge nation={nation} size={24} />
        <PixelText size="small" color={COLORS.muted}>
          POOL {nation.pool} RATING {nation.rating} - TAP A PLAYER TO EDIT -
          KICKER: {squad.players[9].name.toUpperCase()}
        </PixelText>
      </View>
      <View style={[styles.row, styles.headerRow]}>
        <PixelText size="small" color={COLORS.accent} style={styles.number}>
          #
        </PixelText>
        <View style={styles.portraitSpace} />
        <PixelText size="small" color={COLORS.accent} style={styles.name}>
          NAME
        </PixelText>
        <PixelText size="small" color={COLORS.accent} style={styles.position}>
          POSITION
        </PixelText>
        {ROSTER_COLUMNS.map((column) => (
          <PixelText
            key={column.label}
            size="small"
            color={COLORS.accent}
            style={styles.stat}
          >
            {column.label}
          </PixelText>
        ))}
      </View>
      <FlatList
        data={squad.players}
        keyExtractor={(player) => player.id}
        renderItem={({ item }) => (
          <Pressable
            accessibilityRole="button"
            accessibilityLabel={`Edit ${item.name}`}
            disabled={!onEdit}
            onPress={() => onEdit?.(item.id)}
            style={[
              styles.row,
              item.number === STARTERS + 1 && styles.benchStart,
            ]}
          >
            <PixelText size="small" style={styles.number}>
              {item.number}
            </PixelText>
            <PlayerPortrait
              skinTone={item.skinTone}
              hairStyle={item.hairStyle}
              hairColor={item.hairColor}
              facialHair={item.facialHair}
              size={16}
            />
            <PixelText size="small" style={styles.name}>
              {item.name.toUpperCase()}
            </PixelText>
            <PixelText
              size="small"
              color={COLORS.muted}
              style={styles.position}
            >
              {positionLabel(item)}
            </PixelText>
            {ROSTER_COLUMNS.map((column) => (
              <PixelText
                key={column.label}
                size="small"
                color={column.key === "ovr" ? COLORS.accent : COLORS.text}
                style={styles.stat}
              >
                {column.key === "ovr" ? overall(item) : item[column.key]}
              </PixelText>
            ))}
          </Pressable>
        )}
      />
    </ScreenFrame>
  );
}

const styles = StyleSheet.create({
  summary: { flexDirection: "row", alignItems: "center", gap: 10 },
  row: {
    flexDirection: "row",
    alignItems: "center",
    paddingVertical: 5,
    borderBottomWidth: 1,
    borderBottomColor: COLORS.panel,
  },
  headerRow: { borderBottomColor: COLORS.panelBorder, borderBottomWidth: 2 },
  benchStart: { borderTopWidth: 2, borderTopColor: COLORS.panelBorder },
  number: { width: 32 },
  portraitSpace: { width: 16 },
  name: { flex: 3 },
  position: { flex: 3 },
  stat: { width: 40, textAlign: "right" },
});
