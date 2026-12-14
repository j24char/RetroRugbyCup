import fs from "node:fs";
import path from "node:path";
import Ajv2020 from "ajv/dist/2020";
import { NATIONS, POOLS, nationByCode, nationsInPool } from "./nations";
import { NAME_MAX_LENGTH } from "./names";
import {
  ATTRIBUTES,
  SQUAD_SIZE,
  STARTERS,
  generateSquad,
  overall,
} from "./squads";
import {
  DEFAULT_EXHIBITION,
  buildExhibitionConfig,
  isValidSetup,
} from "./matchConfig";

const HEX = /^#[0-9A-F]{6}$/;

test("24 nations in the six 2027 pools, four each, with valid colours and ratings", () => {
  expect(NATIONS).toHaveLength(24);
  expect(new Set(NATIONS.map((nation) => nation.code)).size).toBe(24);
  for (const pool of POOLS) {
    const members = nationsInPool(pool);
    expect(members).toHaveLength(4);
    expect(members.map((nation) => nation.poolSeed)).toEqual([1, 2, 3, 4]);
  }
  for (const nation of NATIONS) {
    expect(nation.primaryColor).toMatch(HEX);
    expect(nation.secondaryColor).toMatch(HEX);
    expect(nation.rating).toBeGreaterThanOrEqual(1);
    expect(nation.rating).toBeLessThanOrEqual(100);
  }
  // The draw as confirmed by World Rugby (3 Dec 2025).
  expect(nationsInPool("A").map((nation) => nation.name)).toEqual([
    "New Zealand",
    "Australia",
    "Chile",
    "Hong Kong China",
  ]);
  expect(nationByCode("ZIM").pool).toBe("F");
});

test("squads are deterministic, 23 players, valid attributes and unique names", () => {
  for (const nation of NATIONS) {
    const squad = generateSquad(nation);
    expect(generateSquad(nation)).toEqual(squad);
    expect(squad.players).toHaveLength(SQUAD_SIZE);
    expect(new Set(squad.players.map((player) => player.name)).size).toBe(
      SQUAD_SIZE,
    );
    expect(squad.primaryKickerId).toBe(`${nation.code}-10`);
    squad.players.forEach((player, index) => {
      expect(player.number).toBe(index + 1);
      if (index < STARTERS) {
        expect(player.position).toBe(index + 1);
      }
      expect(player.name.length).toBeLessThanOrEqual(NAME_MAX_LENGTH);
      for (const attribute of ATTRIBUTES) {
        expect(player[attribute]).toBeGreaterThanOrEqual(1);
        expect(player[attribute]).toBeLessThanOrEqual(100);
      }
      expect(player.skinTone).toBeLessThanOrEqual(5);
      expect(player.hairStyle).toBeGreaterThanOrEqual(1);
      expect(player.hairStyle).toBeLessThanOrEqual(8);
      expect(player.hairColor).toBeLessThanOrEqual(7);
      expect(player.facialHair).toBeLessThanOrEqual(3);
    });
  }
  expect(generateSquad(nationByCode("NZL"), 1)).not.toEqual(
    generateSquad(nationByCode("NZL"), 2),
  );
});

test("stronger nations field stronger squads, and position biases show", () => {
  const average = (code: string) => {
    const players = generateSquad(nationByCode(code)).players;
    return (
      players.reduce((sum, player) => sum + overall(player), 0) / players.length
    );
  };
  expect(average("RSA")).toBeGreaterThan(average("HKG") + 20);
  const squad = generateSquad(nationByCode("FRA"));
  expect(squad.players[9].kicking).toBeGreaterThan(squad.players[0].kicking);
  expect(squad.players[0].strength).toBeGreaterThan(squad.players[13].strength);
});

test("an exhibition setup builds a match.start payload that matches the bridge schema", () => {
  const schema = JSON.parse(
    fs.readFileSync(
      path.resolve(__dirname, "../../../schema/bridge.schema.json"),
      "utf8",
    ),
  );
  const ajv = new Ajv2020({ allErrors: true });
  const validate = ajv.compile({ ...schema, $ref: "#/$defs/MatchConfig" });
  const config = buildExhibitionConfig(
    {
      ...DEFAULT_EXHIBITION,
      homeCode: "WAL",
      awayCode: "ENG",
      userSide: "away",
    },
    42,
  );
  expect(validate(config)).toBe(true);
  expect(validate.errors ?? []).toEqual([]);
  expect(config.home.name).toBe("Wales");
  expect(config.home.starters).toHaveLength(15);
  expect(config.away.bench).toHaveLength(8);
  expect(config.home.primaryKickerId).toBe("home-10");
  expect(config.away.bench[0].id).toBe("away-b1");
  expect(config.userSide).toBe("away");
  expect(
    isValidSetup({
      ...DEFAULT_EXHIBITION,
      awayCode: DEFAULT_EXHIBITION.homeCode,
    }),
  ).toBe(false);
});
