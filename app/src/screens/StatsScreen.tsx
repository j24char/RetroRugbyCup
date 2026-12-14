// M8 (PRD 11.4 "Stats"): match history and cumulative leaders. The screen is not yet
// reachable from a menu; the main menu (M9) and World Cup hub (M10) will open it with
// the saved history.
import { FlatList, StyleSheet, Text, View } from "react-native";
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
}

export const LEADER_COUNT = 5;

export const LEADER_TABLES: { stat: StatKey; title: string; unit: string }[] = [
  { stat: "tries", title: "Tries", unit: "" },
  { stat: "tacklesMade", title: "Tackles", unit: "" },
  { stat: "metersGained", title: "Metres", unit: " m" },
];

export interface LeaderTable {
  title: string;
  rows: { id: string; name: string; teamName: string; value: string }[];
}

/** What the screen shows, kept apart from layout so it can be tested. */
export function statsScreenModel(
  history: MatchRecord[],
  tournamentId?: string,
): { matches: MatchRecord[]; tables: LeaderTable[] } {
  const matches = tournamentId
    ? history.filter((record) => record.tournamentId === tournamentId)
    : history;
  const totals = aggregatePlayers(matches);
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
      <Text style={styles.cardTitle}>
        {record.homeName} {record.result.home.points} -{" "}
        {record.result.away.points} {record.awayName}
      </Text>
      <Text style={styles.muted}>
        {record.playedAt.slice(0, 10)} · {record.mode}
      </Text>
      {scorers.length > 0 && (
        <Text style={styles.body}>
          Tries:{" "}
          {scorers
            .map((scorer) =>
              scorer.tries > 1
                ? `${scorer.name} ×${scorer.tries}`
                : scorer.name,
            )
            .join(", ")}
        </Text>
      )}
      {matchSummary(record)
        .slice(1)
        .map((line) => (
          <View key={line.label} style={styles.row}>
            <Text style={[styles.body, styles.cell]}>{line.home}</Text>
            <Text style={[styles.muted, styles.label]}>{line.label}</Text>
            <Text style={[styles.body, styles.cell, styles.right]}>
              {line.away}
            </Text>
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
          <Text style={styles.cardTitle}>{table.title}</Text>
          {table.rows.length === 0 && <Text style={styles.muted}>—</Text>}
          {table.rows.map((row, index) => (
            <Text key={row.id} style={styles.body}>
              {index + 1}. {row.name} ({row.teamName}) {row.value}
            </Text>
          ))}
        </View>
      ))}
    </View>
  );
}

export default function StatsScreen({
  history,
  tournamentId,
}: StatsScreenProps) {
  const { matches, tables } = statsScreenModel(history, tournamentId);
  return (
    <FlatList
      style={styles.screen}
      data={matches}
      keyExtractor={(record) => record.id}
      ListHeaderComponent={
        <View>
          <Text style={styles.heading}>
            {tournamentId ? "Tournament leaders" : "Career leaders"}
          </Text>
          <Leaders tables={tables} />
          <Text style={styles.heading}>Recent matches</Text>
        </View>
      }
      ListEmptyComponent={
        <Text style={styles.muted}>No matches played yet.</Text>
      }
      renderItem={({ item }) => <MatchCard record={item} />}
    />
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: "#16213E", padding: 12 },
  heading: {
    color: "#F4F1DC",
    fontSize: 20,
    fontWeight: "bold",
    marginVertical: 8,
  },
  card: {
    backgroundColor: "#1F2B4D",
    borderRadius: 6,
    padding: 10,
    marginBottom: 8,
  },
  cardTitle: { color: "#F4F1DC", fontSize: 16, fontWeight: "bold" },
  body: { color: "#F4F1DC", fontSize: 13 },
  muted: { color: "#9AA3B8", fontSize: 12 },
  row: { flexDirection: "row", alignItems: "center" },
  cell: { flex: 1 },
  label: { flex: 2, textAlign: "center" },
  right: { textAlign: "right" },
  leaders: { flexDirection: "row", flexWrap: "wrap", gap: 8 },
  leaderTable: {
    flexGrow: 1,
    minWidth: 180,
    backgroundColor: "#1F2B4D",
    borderRadius: 6,
    padding: 10,
  },
});
