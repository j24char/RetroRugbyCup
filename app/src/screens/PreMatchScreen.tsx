// PRD 11.4 (8): confirm the lineup, the kicker and the half length, then kick off.
import { StyleSheet, View } from "react-native";
import { NationBadge } from "../components/NationBadge";
import { OptionRow } from "../components/OptionRow";
import { PixelButton } from "../components/PixelButton";
import { PixelText } from "../components/PixelText";
import { ScreenFrame } from "../components/ScreenFrame";
import {
  DIFFICULTIES,
  HALF_LENGTHS,
  type Difficulty,
  type HalfLength,
} from "../data/matchConfig";
import { nationByCode } from "../data/nations";
import type { SquadPlayer } from "../data/squads";
import type { Lineup } from "../tournament/types";
import { COLORS } from "../theme";

export interface PreMatchProps {
  title: string;
  stageLabel: string;
  homeCode: string;
  awayCode: string;
  userCode: string;
  players: SquadPlayer[];
  lineup: Lineup;
  warnings: string[];
  halfLengthSeconds: HalfLength;
  difficulty: Difficulty;
  onSettings: (halfLengthSeconds: HalfLength, difficulty: Difficulty) => void;
  onLineup: () => void;
  onKickOff: () => void;
  onBack: () => void;
}

export default function PreMatchScreen(props: PreMatchProps) {
  const home = nationByCode(props.homeCode);
  const away = nationByCode(props.awayCode);
  const kicker = props.players.find(
    (player) => player.id === props.lineup.kickerId,
  );
  return (
    <ScreenFrame
      title={props.title}
      onBack={props.onBack}
      action={<PixelButton label="KICK OFF" small onPress={props.onKickOff} />}
    >
      <PixelText size="small" color={COLORS.accent}>
        {props.stageLabel}
      </PixelText>
      <View style={styles.matchup}>
        {[home, away].map((nation) => (
          <View key={nation.code} style={styles.team}>
            <NationBadge nation={nation} size={28} />
            <PixelText
              color={
                nation.code === props.userCode ? COLORS.accent : COLORS.text
              }
            >
              {nation.name.toUpperCase()}
            </PixelText>
            <PixelText size="small" color={COLORS.muted}>
              RATING {nation.rating}
            </PixelText>
          </View>
        ))}
      </View>
      <PixelText size="small">
        KICKER: {(kicker?.name ?? "-").toUpperCase()}
      </PixelText>
      {props.warnings.map((warning) => (
        <PixelText key={warning} size="small" color={COLORS.danger}>
          {warning.toUpperCase()}
        </PixelText>
      ))}
      <OptionRow
        label="HALVES"
        value={props.halfLengthSeconds}
        onChange={(value) => props.onSettings(value, props.difficulty)}
        options={HALF_LENGTHS.map((value) => ({
          value,
          label: `${value / 60} MIN`,
        }))}
      />
      <OptionRow
        label="DIFFICULTY"
        value={props.difficulty}
        onChange={(value) => props.onSettings(props.halfLengthSeconds, value)}
        options={DIFFICULTIES.map((value) => ({
          value,
          label: value.toUpperCase(),
        }))}
      />
      <PixelButton label="LINEUP" small onPress={props.onLineup} />
    </ScreenFrame>
  );
}

const styles = StyleSheet.create({
  matchup: { flexDirection: "row", gap: 16 },
  team: {
    flex: 1,
    gap: 6,
    padding: 10,
    borderWidth: 2,
    borderColor: COLORS.panelBorder,
    backgroundColor: COLORS.panel,
  },
});
