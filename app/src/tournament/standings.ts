// TRN-03..05: pool tables, tie-breakers and the ranking of third-placed teams.
import { nationByCode, nationsInPool, type PoolId } from "../data/nations";
import { matchPoints } from "./points";
import type { Fixture } from "./types";

export interface TableRow {
  code: string;
  played: number;
  won: number;
  drawn: number;
  lost: number;
  pointsFor: number;
  pointsAgainst: number;
  triesFor: number;
  triesAgainst: number;
  bonus: number;
  points: number;
}

export function pointsDifference(row: TableRow): number {
  return row.pointsFor - row.pointsAgainst;
}

export function triesDifference(row: TableRow): number {
  return row.triesFor - row.triesAgainst;
}

function emptyRow(code: string): TableRow {
  return {
    code,
    played: 0,
    won: 0,
    drawn: 0,
    lost: 0,
    pointsFor: 0,
    pointsAgainst: 0,
    triesFor: 0,
    triesAgainst: 0,
    bonus: 0,
    points: 0,
  };
}

function addResult(
  row: TableRow,
  scoreFor: number,
  scoreAgainst: number,
  triesFor: number,
  triesAgainst: number,
): void {
  const outcome = matchPoints(scoreFor, scoreAgainst, triesFor);
  row.played += 1;
  row.won += outcome.win ? 1 : 0;
  row.drawn += outcome.draw ? 1 : 0;
  row.lost += outcome.loss ? 1 : 0;
  row.pointsFor += scoreFor;
  row.pointsAgainst += scoreAgainst;
  row.triesFor += triesFor;
  row.triesAgainst += triesAgainst;
  row.bonus += (outcome.tryBonus ? 1 : 0) + (outcome.losingBonus ? 1 : 0);
  row.points += outcome.points;
}

/** After the competition points: PD, try difference, points scored, tries scored, rating. */
function compareAfterPoints(a: TableRow, b: TableRow): number {
  return (
    pointsDifference(b) - pointsDifference(a) ||
    triesDifference(b) - triesDifference(a) ||
    b.pointsFor - a.pointsFor ||
    b.triesFor - a.triesFor ||
    nationByCode(b.code).rating - nationByCode(a.code).rating ||
    a.code.localeCompare(b.code)
  );
}

/** Result of the match between two teams for `code`: 1 won, -1 lost, 0 drawn or not played. */
function headToHead(fixtures: Fixture[], code: string, other: string): number {
  for (const fixture of fixtures) {
    if (!fixture.result) {
      continue;
    }
    const pair = [fixture.home, fixture.away];
    if (pair.includes(code) && pair.includes(other)) {
      if (fixture.result.winner === code) {
        return 1;
      }
      if (fixture.result.winner === other) {
        return -1;
      }
      return 0;
    }
  }
  return 0;
}

/**
 * TRN-04: competition points; head-to-head when exactly two teams are level; then points
 * difference, try difference, points scored, tries scored, nation rating.
 */
export function sortTable(rows: TableRow[], fixtures: Fixture[]): TableRow[] {
  const byPoints = [...rows].sort((a, b) => b.points - a.points);
  const result: TableRow[] = [];
  let index = 0;
  while (index < byPoints.length) {
    const group = byPoints.filter(
      (row) => row.points === byPoints[index].points,
    );
    if (group.length === 2) {
      const h2h = headToHead(fixtures, group[0].code, group[1].code);
      if (h2h !== 0) {
        result.push(...(h2h > 0 ? group : [group[1], group[0]]));
        index += group.length;
        continue;
      }
    }
    result.push(...group.sort(compareAfterPoints));
    index += group.length;
  }
  return result;
}

export function poolTable(pool: PoolId, fixtures: Fixture[]): TableRow[] {
  const rows: Record<string, TableRow> = {};
  for (const nation of nationsInPool(pool)) {
    rows[nation.code] = emptyRow(nation.code);
  }
  const poolFixtures = fixtures.filter(
    (fixture) => fixture.stage === "pool" && fixture.pool === pool,
  );
  for (const fixture of poolFixtures) {
    if (!fixture.result) {
      continue;
    }
    const { home, away } = fixture.result;
    addResult(
      rows[fixture.home],
      home.points,
      away.points,
      home.tries,
      away.tries,
    );
    addResult(
      rows[fixture.away],
      away.points,
      home.points,
      away.tries,
      home.tries,
    );
  }
  return sortTable(Object.values(rows), poolFixtures);
}

/** TRN-05: third-placed teams ranked by points, PD, try difference, points and tries scored. */
export function rankThirds(
  thirds: { pool: PoolId; row: TableRow }[],
): { pool: PoolId; row: TableRow }[] {
  return [...thirds].sort(
    (a, b) => b.row.points - a.row.points || compareAfterPoints(a.row, b.row),
  );
}
