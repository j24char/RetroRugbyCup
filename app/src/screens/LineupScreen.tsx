// PRD 11.4 (4) / SQD-01..02: the user's lineup. Tap a player, then another, to swap them
// (starters and replacements alike); MAKE KICKER picks the primary goal kicker; EDIT opens the
// name and look editor (PLY-04). Shows each player's stamina and injury status.
import { useState } from "react";
import { FlatList, StyleSheet, View } from "react-native";
import { PixelButton } from "../components/PixelButton";
import { PixelText } from "../components/PixelText";
import { PlayerPortrait } from "../components/PlayerPortrait";
import { ScreenFrame } from "../components/ScreenFrame";
import {
  POSITION_NAMES,
  STARTERS,
  overall,
  type SquadPlayer,
} from "../data/squads";
import { isInjured, setKicker, swapPlayers } from "../tournament/lineup";
import type { Lineup, SquadCondition } from "../tournament/types";
import { COLORS } from "../theme";

export interface LineupScreenProps {
  title: string;
  /** The squad with overrides applied. */
  players: SquadPlayer[];
  lineup: Lineup;
  condition?: Record<string, SquadCondition>;
  onChange: (lineup: Lineup) => void;
  onEdit: (playerId: string) => void;
  onBack: () => void;
}

export function staminaText(condition: SquadCondition | undefined): string {
  return `${Math.round(100 - (condition?.fatigue ?? 0))}%`;
}

export default function LineupScreen({
  title,
  players,
  lineup,
  condition = {},
  onChange,
  onEdit,
  onBack,
}: LineupScreenProps) {
  const [selected, setSelected] = useState<string | null>(null);
  const byId = new Map(players.map((player) => [player.id, player]));
  const order = [...lineup.starters, ...lineup.bench];
  const selectedIsStarter =
    selected !== null && lineup.starters.includes(selected);

  const tap = (playerId: string) => {
    if (selected === null) {
      setSelected(playerId);
    } else if (selected === playerId) {
      setSelected(null);
    } else {
      onChange(swapPlayers(lineup, selected, playerId));
      setSelected(null);
    }
  };

  return (
    <ScreenFrame
      title={title}
      onBack={onBack}
      scroll={false}
      action={
        <View style={styles.actions}>
          <PixelButton
            label="KICKER"
            small
            disabled={!selectedIsStarter}
            onPress={() => selected && onChange(setKicker(lineup, selected))}
          />
          <PixelButton
            label="EDIT"
            small
            disabled={selected === null}
            onPress={() => selected && onEdit(selected)}
          />
        </View>
      }
    >
      <PixelText size="small" color={COLORS.muted}>
        {selected
          ? "TAP ANOTHER PLAYER TO SWAP"
          : "TAP A PLAYER, THEN ANOTHER TO SWAP THEM"}
      </PixelText>
      <FlatList
        data={order}
        keyExtractor={(id) => id}
        renderItem={({ item, index }) => {
          const player = byId.get(item)!;
          const injured = isInjured(condition, item);
          const shirt = index + 1;
          const role =
            index < STARTERS
              ? (POSITION_NAMES[shirt] ?? "")
              : `REP ${POSITION_NAMES[player.position] ?? ""}`;
          return (
            <View
              style={[
                styles.row,
                index === STARTERS && styles.benchStart,
                selected === item && styles.selected,
              ]}
            >
              <PixelButton
                label={String(shirt)}
                small
                selected={selected === item}
                onPress={() => tap(item)}
                style={styles.shirt}
              />
              <PlayerPortrait
                skinTone={player.skinTone}
                hairStyle={player.hairStyle}
                hairColor={player.hairColor}
                facialHair={player.facialHair}
                size={24}
              />
              <PixelText size="small" style={styles.name}>
                {player.name.toUpperCase()}
                {item === lineup.kickerId ? "  (K)" : ""}
              </PixelText>
              <PixelText size="small" color={COLORS.muted} style={styles.role}>
                {role.toUpperCase()}
              </PixelText>
              <PixelText size="small" style={styles.stat}>
                {overall(player)}
              </PixelText>
              <PixelText
                size="small"
                color={injured ? COLORS.danger : COLORS.text}
                style={styles.condition}
              >
                {injured
                  ? `INJ ${condition[item].injuredMatchesRemaining}`
                  : staminaText(condition[item])}
              </PixelText>
            </View>
          );
        }}
      />
    </ScreenFrame>
  );
}

const styles = StyleSheet.create({
  actions: { flexDirection: "row", gap: 8 },
  row: {
    flexDirection: "row",
    alignItems: "center",
    gap: 10,
    paddingVertical: 3,
  },
  benchStart: {
    borderTopWidth: 2,
    borderTopColor: COLORS.panelBorder,
    marginTop: 4,
    paddingTop: 7,
  },
  selected: { backgroundColor: COLORS.panel },
  shirt: { width: 52 },
  name: { flex: 3 },
  role: { flex: 3 },
  stat: { width: 32, textAlign: "right" },
  condition: { width: 64, textAlign: "right" },
});
