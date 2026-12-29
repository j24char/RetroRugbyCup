// PRD 11.4 (10): score, try scorers and the key stats (PRD 12), then Continue (or Rematch).
import { StyleSheet, View } from "react-native";
import { PixelButton } from "../components/PixelButton";
import { PixelText } from "../components/PixelText";
import { ScreenFrame } from "../components/ScreenFrame";
import { matchSummary, tryScorers, type MatchRecord } from "../state/stats";
import { COLORS } from "../theme";

export interface PostMatchProps {
  record: MatchRecord;
  headline?: string;
  onContinue: () => void;
  onRematch?: () => void;
}

export function decidedByText(record: MatchRecord): string {
  switch (record.result.decidedBy) {
    case "extra_time":
      return "AFTER EXTRA TIME";
    case "kick_shootout":
      return "ON THE KICKING SHOOTOUT";
    default:
      return "FULL TIME";
  }
}

export default function PostMatchScreen({
  record,
  headline,
  onContinue,
  onRematch,
}: PostMatchProps) {
  const scorers = tryScorers(record);
  return (
    <ScreenFrame
      title={decidedByText(record)}
      action={
        <View style={styles.actions}>
          {onRematch && (
            <PixelButton label="REMATCH" small onPress={onRematch} />
          )}
          <PixelButton label="CONTINUE" small onPress={onContinue} />
        </View>
      }
    >
      <PixelText size="heading" style={styles.center}>
        {record.homeName.toUpperCase()} {record.result.home.points} -{" "}
        {record.result.away.points} {record.awayName.toUpperCase()}
      </PixelText>
      {headline ? (
        <PixelText color={COLORS.accent} style={styles.center}>
          {headline}
        </PixelText>
      ) : null}
      <PixelText size="small" color={COLORS.muted}>
        TRIES:{" "}
        {scorers.length > 0
          ? scorers
              .map((scorer) =>
                scorer.tries > 1
                  ? `${scorer.name} x${scorer.tries}`
                  : scorer.name,
              )
              .join(", ")
              .toUpperCase()
          : "NONE"}
      </PixelText>
      <View style={styles.card}>
        {matchSummary(record)
          .slice(1)
          .map((line) => (
            <View key={line.label} style={styles.row}>
              <PixelText size="small" style={styles.cell}>
                {line.home}
              </PixelText>
              <PixelText size="small" color={COLORS.muted} style={styles.label}>
                {line.label.toUpperCase()}
              </PixelText>
              <PixelText size="small" style={[styles.cell, styles.right]}>
                {line.away}
              </PixelText>
            </View>
          ))}
      </View>
    </ScreenFrame>
  );
}

const styles = StyleSheet.create({
  actions: { flexDirection: "row", gap: 8 },
  center: { textAlign: "center" },
  card: {
    padding: 10,
    gap: 4,
    borderWidth: 2,
    borderColor: COLORS.panelBorder,
    backgroundColor: COLORS.panel,
  },
  row: { flexDirection: "row", alignItems: "center" },
  cell: { flex: 1 },
  label: { flex: 2, textAlign: "center" },
  right: { textAlign: "right" },
});
