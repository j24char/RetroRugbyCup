// PRD 11.4 (2) / EXH-01: pick the two nations, your side, half length and difficulty.
import { useState, type ReactNode } from "react";
import { Pressable, StyleSheet, View } from "react-native";
import { NationBadge } from "../components/NationBadge";
import { NationGrid } from "../components/NationGrid";
import { OptionRow } from "../components/OptionRow";
import { PixelButton } from "../components/PixelButton";
import { PixelText } from "../components/PixelText";
import { ScreenFrame } from "../components/ScreenFrame";
import {
  DIFFICULTIES,
  HALF_LENGTHS,
  isValidSetup,
  type ExhibitionSetup,
} from "../data/matchConfig";
import { nationByCode } from "../data/nations";
import { COLORS } from "../theme";

export interface ExhibitionSetupProps {
  initial: ExhibitionSetup;
  onKickOff: (setup: ExhibitionSetup) => void;
  onBack: () => void;
}

type Picking = "home" | "away";

export default function ExhibitionSetupScreen({
  initial,
  onKickOff,
  onBack,
}: ExhibitionSetupProps) {
  const [setup, setSetup] = useState<ExhibitionSetup>(initial);
  const [picking, setPicking] = useState<Picking>("home");
  const home = nationByCode(setup.homeCode);
  const away = nationByCode(setup.awayCode);
  const update = (change: Partial<ExhibitionSetup>) =>
    setSetup((current) => ({ ...current, ...change }));

  return (
    <ScreenFrame
      title="EXHIBITION"
      onBack={onBack}
      action={
        <PixelButton
          label="KICK OFF"
          small
          onPress={() => onKickOff(setup)}
          disabled={!isValidSetup(setup)}
        />
      }
    >
      <View style={styles.matchup}>
        {(["home", "away"] as const).map((side) => {
          const nation = side === "home" ? home : away;
          return (
            <PixelButtonCard
              key={side}
              heading={side === "home" ? "HOME" : "AWAY"}
              name={nation.name.toUpperCase()}
              active={picking === side}
              onPress={() => setPicking(side)}
              badge={<NationBadge nation={nation} size={20} />}
            />
          );
        })}
      </View>
      <PixelText size="small" color={COLORS.muted}>
        PICK THE {picking === "home" ? "HOME" : "AWAY"} NATION:
      </PixelText>
      <NationGrid
        selectedCode={picking === "home" ? setup.homeCode : setup.awayCode}
        onSelect={(nation) => {
          if (picking === "home") {
            update({ homeCode: nation.code });
            setPicking("away");
          } else {
            update({ awayCode: nation.code });
          }
        }}
      />
      <OptionRow
        label="YOU PLAY"
        value={setup.userSide}
        onChange={(userSide) => update({ userSide })}
        options={[
          { value: "home" as const, label: home.code },
          { value: "away" as const, label: away.code },
        ]}
      />
      <OptionRow
        label="HALVES"
        value={setup.halfLengthSeconds}
        onChange={(halfLengthSeconds) => update({ halfLengthSeconds })}
        options={HALF_LENGTHS.map((value) => ({
          value,
          label: `${value / 60} MIN`,
        }))}
      />
      <OptionRow
        label="DIFFICULTY"
        value={setup.difficulty}
        onChange={(difficulty) => update({ difficulty })}
        options={DIFFICULTIES.map((value) => ({
          value,
          label: value.toUpperCase(),
        }))}
      />
      {!isValidSetup(setup) && (
        <PixelText size="small" color={COLORS.danger}>
          PICK TWO DIFFERENT NATIONS.
        </PixelText>
      )}
    </ScreenFrame>
  );
}

function PixelButtonCard({
  heading,
  name,
  active,
  onPress,
  badge,
}: {
  heading: string;
  name: string;
  active: boolean;
  onPress: () => void;
  badge: ReactNode;
}) {
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityState={{ selected: active }}
      onPress={onPress}
      style={[styles.card, active && styles.cardActive]}
    >
      <PixelText size="small" color={active ? COLORS.background : COLORS.muted}>
        {heading}
      </PixelText>
      {badge}
      <PixelText
        color={active ? COLORS.background : COLORS.text}
        style={styles.cardName}
      >
        {name}
      </PixelText>
      <PixelText size="small" color={active ? COLORS.background : COLORS.muted}>
        {active ? "PICKING" : "CHANGE"}
      </PixelText>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  matchup: { flexDirection: "row", gap: 16 },
  card: {
    flex: 1,
    flexDirection: "row",
    alignItems: "center",
    gap: 10,
    padding: 8,
    borderWidth: 2,
    borderColor: COLORS.panelBorder,
    backgroundColor: COLORS.panel,
  },
  cardActive: { backgroundColor: COLORS.accent },
  cardName: { flex: 1 },
});
