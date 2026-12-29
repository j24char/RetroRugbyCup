// PRD 11.4 (7): the knockout bracket — Round of 16, quarter-finals, semi-finals, bronze final
// and final, in bracket.json order. Matches not yet known show their slots.
import { ScrollView, StyleSheet, View } from "react-native";
import { PixelText } from "../components/PixelText";
import { ScreenFrame } from "../components/ScreenFrame";
import { BRACKET } from "../tournament/tournament";
import type { Fixture, Tournament } from "../tournament/types";
import { COLORS } from "../theme";

interface Slot {
  id: string;
  home: string;
  away: string;
}

const COLUMNS: { title: string; slots: Slot[] }[] = [
  { title: "ROUND OF 16", slots: BRACKET.roundOf16 },
  { title: "QUARTER-FINALS", slots: BRACKET.quarterFinals },
  { title: "SEMI-FINALS", slots: BRACKET.semiFinals },
  { title: "FINALS", slots: [BRACKET.final, BRACKET.bronzeFinal] },
];

/** "A1" -> "WIN A", "3RD:A1" -> "3RD C/E/F" style placeholders, "W:QF-1" -> "W QF-1". */
export function slotLabel(slot: string): string {
  if (slot.startsWith("3RD:")) {
    return "BEST 3RD";
  }
  if (slot.startsWith("W:") || slot.startsWith("L:")) {
    return `${slot[0] === "W" ? "W" : "L"} ${slot.slice(2)}`;
  }
  return `${slot[1] === "1" ? "WIN" : "2ND"} ${slot[0]}`;
}

function MatchBox({
  slot,
  fixture,
  user,
}: {
  slot: Slot;
  fixture?: Fixture;
  user: string;
}) {
  const line = (side: "home" | "away") => {
    const code = fixture?.[side];
    const score = fixture?.result?.[side].points;
    const winner = fixture?.result?.winner === code;
    return (
      <View style={styles.line}>
        <PixelText
          size="small"
          color={
            code === user ? COLORS.accent : winner ? COLORS.text : COLORS.muted
          }
          style={styles.code}
        >
          {code ?? slotLabel(slot[side])}
        </PixelText>
        <PixelText size="small" color={winner ? COLORS.text : COLORS.muted}>
          {score ?? ""}
        </PixelText>
      </View>
    );
  };
  return (
    <View style={styles.box}>
      <PixelText size="small" color={COLORS.muted}>
        {slot.id === "BRONZE" ? "BRONZE" : slot.id}
      </PixelText>
      {line("home")}
      {line("away")}
    </View>
  );
}

export default function BracketScreen({
  tournament,
  onBack,
}: {
  tournament: Tournament;
  onBack: () => void;
}) {
  const byId = new Map(
    tournament.fixtures.map((fixture) => [fixture.id, fixture]),
  );
  return (
    <ScreenFrame title="KNOCKOUTS" onBack={onBack} scroll={false}>
      <ScrollView horizontal={false}>
        <View style={styles.columns}>
          {COLUMNS.map((column) => (
            <View key={column.title} style={styles.column}>
              <PixelText size="small" color={COLORS.accent}>
                {column.title}
              </PixelText>
              {column.slots.map((slot) => (
                <MatchBox
                  key={slot.id}
                  slot={slot}
                  fixture={byId.get(slot.id)}
                  user={tournament.userNation}
                />
              ))}
            </View>
          ))}
        </View>
      </ScrollView>
    </ScreenFrame>
  );
}

const styles = StyleSheet.create({
  columns: { flexDirection: "row", gap: 10 },
  column: { flex: 1, gap: 6, justifyContent: "space-around" },
  box: {
    padding: 6,
    gap: 2,
    borderWidth: 2,
    borderColor: COLORS.panelBorder,
    backgroundColor: COLORS.panel,
  },
  line: { flexDirection: "row", justifyContent: "space-between" },
  code: { flex: 1 },
});
