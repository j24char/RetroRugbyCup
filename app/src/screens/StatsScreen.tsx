// M8 (PRD 11.4 "Stats"): match history and cumulative leaders, opened from the main menu.
// Match history is saved once matches report results (M9).
import { FlatList, StyleSheet, View } from "react-native";
import { PixelText } from "../components/PixelText";
import { ScreenFrame } from "../components/ScreenFrame";
import { COLORS } from "../theme";
import {
  aggregatePlayers,
  leaders,
  matchSummary,
  tryScorers,
  type MatchRecord,
  type PlayerTotals,
  type StatKey,
} from "../state/stats";

export interface StatsScreenProps {
  /** Newest first, as kept by addToHistory. */
  history: MatchRecord[];
  /** When set, leaders cover only this tournament's matches. */
  tournamentId?: string;
  /** Career totals by squad player (PRD 11.6). */
  career?: Record<string, PlayerTotals>;
  onBack: () => void;
}

export const LEADER_COUNT = 5;

export const LEADER_TABLES: { stat: StatKey; title: string; unit: string }[] = [
  { stat: "tries", title: "TRIES", unit: "" },
  { stat: "tacklesMade", title: "TACKLES", unit: "" },
  { stat: "metersGained", title: "METRES", unit: " M" },
];

export interface LeaderTable {
  title: string;
  rows: { id: string; name: string; teamName: string; value: string }[];
}

/** What the screen shows, kept apart from layout so it can be tested. */
export function statsScreenModel(
  history: MatchRecord[],
  tournamentId?: string,
  career?: Record<string, PlayerTotals>,
): { matches: MatchRecord[]; tables: LeaderTable[] } {
  const matches = tournamentId
    ? history.filter((record) => record.tournamentId === tournamentId)
    : history;
  // Career leaders come from the stored running totals (PRD 11.6), which go back further than
  // the last 20 matches kept in the history.
  const totals = !tournamentId && career ? career : aggregatePlayers(matches);
  const tables = LEADER_TABLES.map(({ stat, title, unit }) => ({
    title,
    rows: leaders(totals, stat, LEADER_COUNT).map((entry: PlayerTotals) => ({
      id: entry.id,
      name: entry.name,
      teamName: entry.teamName,
      value: `${Math.round(entry[stat])}${unit}`,
    })),
  }));
  return { matches, tables };
}

function MatchCard({ record }: { record: MatchRecord }) {
  const scorers = tryScorers(record);
  return (
    <View style={styles.card}>
      <PixelText>
        {record.homeName} {record.result.home.points} -{" "}
        {record.result.away.points} {record.awayName}
      </PixelText>
      <PixelText size="small" color={COLORS.muted}>
        {record.playedAt.slice(0, 10)} -{" "}
        {record.mode === "world_cup" ? "WORLD CUP" : "EXHIBITION"}
      </PixelText>
      {scorers.length > 0 && (
        <PixelText size="small">
          TRIES:{" "}
          {scorers
            .map((scorer) =>
              scorer.tries > 1
                ? `${scorer.name} x${scorer.tries}`
                : scorer.name,
            )
            .join(", ")}
        </PixelText>
      )}
      {matchSummary(record)
        .slice(1)
        .map((line) => (
          <View key={line.label} style={styles.row}>
            <PixelText size="small" style={styles.cell}>
              {line.home}
            </PixelText>
            <PixelText size="small" color={COLORS.muted} style={styles.label}>
              {line.label}
            </PixelText>
            <PixelText size="small" style={[styles.cell, styles.right]}>
              {line.away}
            </PixelText>
          </View>
        ))}
    </View>
  );
}

function Leaders({ tables }: { tables: LeaderTable[] }) {
  return (
    <View style={styles.leaders}>
      {tables.map((table) => (
        <View key={table.title} style={styles.leaderTable}>
          <PixelText>{table.title}</PixelText>
          {table.rows.length === 0 && (
            <PixelText size="small" color={COLORS.muted}>
              -
            </PixelText>
          )}
          {table.rows.map((row, index) => (
            <PixelText key={row.id} size="small">
              {index + 1}. {row.name} ({row.teamName}) {row.value}
            </PixelText>
          ))}
        </View>
      ))}
    </View>
  );
}

export default function StatsScreen({
  history,
  tournamentId,
  career,
  onBack,
}: StatsScreenProps) {
  const { matches, tables } = statsScreenModel(history, tournamentId, career);
  return (
    <ScreenFrame title="STATS" onBack={onBack} scroll={false}>
      <FlatList
        style={styles.screen}
        data={matches}
        keyExtractor={(record) => record.id}
        ListHeaderComponent={
          <View>
            <PixelText
              size="heading"
              color={COLORS.accent}
              style={styles.heading}
            >
              {tournamentId ? "TOURNAMENT LEADERS" : "CAREER LEADERS"}
            </PixelText>
            <Leaders tables={tables} />
            <PixelText
              size="heading"
              color={COLORS.accent}
              style={styles.heading}
            >
              RECENT MATCHES
            </PixelText>
          </View>
        }
        ListEmptyComponent={
          <PixelText size="small" color={COLORS.muted}>
            NO MATCHES PLAYED YET.
          </PixelText>
        }
        renderItem={({ item }) => <MatchCard record={item} />}
      />
    </ScreenFrame>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  heading: { marginVertical: 8 },
  card: {
    backgroundColor: COLORS.panel,
    borderWidth: 2,
    borderColor: COLORS.panelBorder,
    padding: 10,
    marginBottom: 8,
  },
  row: { flexDirection: "row", alignItems: "center" },
  cell: { flex: 1 },
  label: { flex: 2, textAlign: "center" },
  right: { textAlign: "right" },
  leaders: { flexDirection: "row", flexWrap: "wrap", gap: 8 },
  leaderTable: {
    flexGrow: 1,
    minWidth: 180,
    backgroundColor: COLORS.panel,
    borderWidth: 2,
    borderColor: COLORS.panelBorder,
    padding: 10,
  },
});
