// PRD 11.4 (5): the tournament hub — next fixture, the pool standing, Play Match, and the
// TRN-09 choices once the user's nation is out.
import { StyleSheet, View } from "react-native";
import { NationBadge } from "../components/NationBadge";
import { PixelButton } from "../components/PixelButton";
import { PixelText } from "../components/PixelText";
import { ScreenFrame } from "../components/ScreenFrame";
import { nationByCode } from "../data/nations";
import { poolTable, pointsDifference } from "../tournament/standings";
import {
  STAGE_NAMES,
  isComplete,
  nextUserFixture,
  userEliminated,
} from "../tournament/tournament";
import type { Fixture, Tournament } from "../tournament/types";
import { COLORS } from "../theme";

export interface WorldCupHubProps {
  tournament: Tournament;
  onPlay: () => void;
  onLineup: () => void;
  onPools: () => void;
  onBracket: () => void;
  onSimRest: () => void;
  onNewTournament: () => void;
  onMainMenu: () => void;
}

export function fixtureLabel(fixture: Fixture): string {
  if (fixture.stage === "pool") {
    return `POOL ${fixture.pool} - ROUND ${fixture.round}`;
  }
  return STAGE_NAMES[fixture.stage].toUpperCase();
}

/** How far the user's nation went, for the "out" and "complete" messages. */
export function userFinish(tournament: Tournament): string {
  const played = tournament.fixtures.filter(
    (fixture) =>
      fixture.result &&
      (fixture.home === tournament.userNation ||
        fixture.away === tournament.userNation),
  );
  const last = played[played.length - 1];
  if (!last) {
    return "";
  }
  if (tournament.champion === tournament.userNation) {
    return "WORLD CHAMPIONS!";
  }
  if (last.stage === "final") {
    return "RUNNERS-UP";
  }
  if (last.stage === "bronze") {
    return last.result!.winner === tournament.userNation
      ? "THIRD PLACE"
      : "FOURTH PLACE";
  }
  if (last.stage === "pool") {
    return "OUT IN THE POOLS";
  }
  return `OUT IN THE ${STAGE_NAMES[last.stage].toUpperCase()}`;
}

export default function WorldCupHubScreen(props: WorldCupHubProps) {
  const { tournament } = props;
  const nation = nationByCode(tournament.userNation);
  const next = nextUserFixture(tournament);
  const opponent = next
    ? nationByCode(next.home === nation.code ? next.away : next.home)
    : null;
  const table = poolTable(nation.pool, tournament.fixtures);
  const out = userEliminated(tournament);
  const done = isComplete(tournament);
  return (
    <ScreenFrame title="WORLD CUP" onBack={props.onMainMenu}>
      <View style={styles.columns}>
        <View style={styles.left}>
          <View style={styles.header}>
            <NationBadge nation={nation} size={28} />
            <PixelText size="heading">{nation.name.toUpperCase()}</PixelText>
          </View>
          {next && opponent && (
            <View style={styles.card}>
              <PixelText size="small" color={COLORS.accent}>
                NEXT: {fixtureLabel(next)}
              </PixelText>
              <View style={styles.header}>
                <NationBadge nation={opponent} size={20} />
                <PixelText>V {opponent.name.toUpperCase()}</PixelText>
              </View>
              <PixelText size="small" color={COLORS.muted}>
                RATING {opponent.rating}{" "}
                {next.home === nation.code ? "HOME" : "AWAY"}
              </PixelText>
              <PixelButton label="PLAY MATCH" onPress={props.onPlay} />
            </View>
          )}
          {(out || done) && (
            <View style={styles.card}>
              <PixelText color={COLORS.accent}>
                {userFinish(tournament)}
              </PixelText>
              {done ? (
                <PixelText size="small">
                  CHAMPIONS:{" "}
                  {nationByCode(tournament.champion!).name.toUpperCase()}
                </PixelText>
              ) : (
                <PixelButton
                  label="SIM REST OF TOURNAMENT"
                  onPress={props.onSimRest}
                />
              )}
              <PixelButton
                label="NEW TOURNAMENT"
                small
                onPress={props.onNewTournament}
              />
            </View>
          )}
          <View style={styles.buttons}>
            <PixelButton label="LINEUP" small onPress={props.onLineup} />
            <PixelButton label="POOLS" small onPress={props.onPools} />
            <PixelButton label="BRACKET" small onPress={props.onBracket} />
          </View>
        </View>
        <View style={[styles.card, styles.right]}>
          <PixelText color={COLORS.accent}>POOL {nation.pool}</PixelText>
          <View style={styles.tableRow}>
            <PixelText size="small" color={COLORS.muted} style={styles.team}>
              TEAM
            </PixelText>
            {["P", "W", "PD", "PTS"].map((label) => (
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
          {table.map((row, index) => (
            <View key={row.code} style={styles.tableRow}>
              <PixelText
                size="small"
                color={row.code === nation.code ? COLORS.accent : COLORS.text}
                style={styles.team}
              >
                {index + 1}. {row.code}
              </PixelText>
              {[row.played, row.won, pointsDifference(row), row.points].map(
                (value, column) => (
                  <PixelText key={column} size="small" style={styles.cell}>
                    {value}
                  </PixelText>
                ),
              )}
            </View>
          ))}
        </View>
      </View>
    </ScreenFrame>
  );
}

const styles = StyleSheet.create({
  columns: { flexDirection: "row", gap: 16 },
  left: { flex: 3, gap: 12 },
  right: { flex: 2, alignSelf: "flex-start" },
  header: { flexDirection: "row", alignItems: "center", gap: 10 },
  card: {
    gap: 8,
    padding: 12,
    borderWidth: 2,
    borderColor: COLORS.panelBorder,
    backgroundColor: COLORS.panel,
  },
  buttons: { flexDirection: "row", gap: 8, flexWrap: "wrap" },
  tableRow: { flexDirection: "row", alignItems: "center" },
  team: { flex: 1 },
  cell: { width: 40, textAlign: "right" },
});
