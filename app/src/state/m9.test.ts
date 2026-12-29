// M9 app logic: PLY-04 overrides, career stats by squad player, and the match payloads and
// results the World Cup flow sends and receives, checked against the bridge schema.
import fs from "node:fs";
import path from "node:path";
import Ajv2020 from "ajv/dist/2020";
import { DEFAULT_EXHIBITION, buildExhibitionMatch } from "../data/matchConfig";
import { nationByCode } from "../data/nations";
import { checkName, cycleAppearance, setOverride, withOverrides } from "../data/overrides";
import { generateSquad } from "../data/squads";
import { simulatedMatchResult } from "../match/simResult";
import { defaultLineup, swapPlayers } from "../tournament/lineup";
import { createTournament, nextUserFixture } from "../tournament/tournament";
import { buildWorldCupMatch } from "../tournament/worldCupMatch";
import { addToTotals, buildMatchRecord } from "./stats";

const schema = JSON.parse(fs.readFileSync(path.resolve(__dirname, "../../../schema/bridge.schema.json"), "utf8"));
const ajv = new Ajv2020({ allErrors: true });
const validConfig = ajv.compile({ ...schema, $ref: "#/$defs/MatchConfig" });
const validResult = new Ajv2020({ allErrors: true }).compile({ ...schema, $ref: "#/$defs/MatchResult" });

describe("PLY-04 names and looks", () => {
  test("names: 16 letters max, simple characters, blocklist", () => {
    expect(checkName("  Ava   Tane ")).toEqual({ ok: true, name: "Ava Tane" });
    expect(checkName("").ok).toBe(false);
    expect(checkName("A".repeat(17)).ok).toBe(false);
    expect(checkName("Bad<script>").ok).toBe(false);
    expect(checkName("Shithead").ok).toBe(false);
    expect(checkName("O'Neil-Smith Jr.").ok).toBe(true);
  });

  test("appearance values wrap inside Godot's ranges", () => {
    expect(cycleAppearance("skinTone", 5, 1)).toBe(0);
    expect(cycleAppearance("hairStyle", 1, -1)).toBe(8);
    expect(cycleAppearance("facialHair", 3, 1)).toBe(0);
  });

  test("overrides apply to the squad and an unchanged override is dropped", () => {
    const base = generateSquad(nationByCode("WAL")).players[9];
    let overrides = setOverride({}, base, { name: "Dai Jones", hairColor: (base.hairColor + 1) % 8 });
    const edited = withOverrides(generateSquad(nationByCode("WAL")).players, overrides)[9];
    expect(edited.name).toBe("Dai Jones");
    expect(edited.kicking).toBe(base.kicking);
    overrides = setOverride(overrides, base, { name: base.name, hairColor: base.hairColor });
    expect(overrides).toEqual({});
  });

  test("an edited name goes into the match payload", () => {
    const base = generateSquad(nationByCode("NZL")).players[0];
    const overrides = setOverride({}, base, { name: "Tama Hohepa" });
    const built = buildExhibitionMatch(DEFAULT_EXHIBITION, 5, undefined, overrides);
    expect(built.config.home.starters[0].name).toBe("Tama Hohepa");
  });
});

describe("match payloads and results", () => {
  test("the user's exhibition lineup decides who starts and who kicks", () => {
    const lineup = swapPlayers(defaultLineup("NZL"), "NZL-10", "NZL-22");
    const built = buildExhibitionMatch(DEFAULT_EXHIBITION, 5, lineup);
    expect(built.idMap["home-10"]).toBe("NZL-22");
    expect(built.config.home.primaryKickerId).toBe("home-10");
    expect(validConfig(built.config)).toBe(true);
  });

  test("a World Cup match payload and a simulated result match the bridge schema", () => {
    const tournament = createTournament("SAM", 4);
    const built = buildWorldCupMatch(tournament, nextUserFixture(tournament)!, {}, 8);
    expect(validConfig(built.config)).toBe(true);
    const result = simulatedMatchResult(built.config);
    expect(validResult(result)).toBe(true);
    expect(validResult.errors ?? []).toEqual([]);
    expect(Object.keys(result.squadUpdates)).toHaveLength(46);
  });

  test("career totals follow the squad player, whatever shirt he wore", () => {
    const first = buildExhibitionMatch(DEFAULT_EXHIBITION, 1);
    const swapped = buildExhibitionMatch(DEFAULT_EXHIBITION, 2, swapPlayers(defaultLineup("NZL"), "NZL-11", "NZL-14"));
    const scoreFor = (matchId: string, config: typeof first.config) => {
      const result = simulatedMatchResult(config);
      for (const stats of Object.values(result.playerStats)) {
        stats.tries = 0;
      }
      result.playerStats[matchId].tries = 1;
      return result;
    };
    let totals = addToTotals({}, buildMatchRecord(first.config, scoreFor("home-11", first.config), { id: "a", playedAt: "", idMap: first.idMap }));
    // Second match: NZL-11 now wears 14.
    totals = addToTotals(totals, buildMatchRecord(swapped.config, scoreFor("home-14", swapped.config), { id: "b", playedAt: "", idMap: swapped.idMap }));
    expect(totals["NZL-11"].tries).toBe(2);
    expect(totals["NZL-11"].matches).toBe(2);
  });
});
