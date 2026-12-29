// TRN-07: the match.start for the user's next World Cup fixture.
import { buildMatch, type BuiltMatch } from "../data/matchConfig";
import { nationByCode } from "../data/nations";
import type { Overrides } from "../data/overrides";
import { generateSquad } from "../data/squads";
import { checkLineup } from "./lineup";
import type { Fixture, Tournament } from "./types";

export interface WorldCupMatch extends BuiltMatch {
  fixtureId: string;
  warnings: string[];
}

export function buildWorldCupMatch(
  tournament: Tournament,
  fixture: Fixture,
  overrides: Overrides,
  seed: number,
): WorldCupMatch {
  const userSide = fixture.home === tournament.userNation ? "home" : "away";
  const players = generateSquad(nationByCode(tournament.userNation)).players;
  const checked = checkLineup(tournament.lineup, tournament.condition, players);
  const user = { lineup: checked.lineup, condition: tournament.condition };
  const built = buildMatch({
    mode: "world_cup",
    matchType: fixture.stage === "pool" ? "pool" : "knockout",
    homeCode: fixture.home,
    awayCode: fixture.away,
    userSide,
    halfLengthSeconds: tournament.halfLengthSeconds,
    difficulty: tournament.difficulty,
    seed,
    home: userSide === "home" ? user : {},
    away: userSide === "away" ? user : {},
    overrides,
  });
  return { ...built, fixtureId: fixture.id, warnings: checked.warnings };
}
