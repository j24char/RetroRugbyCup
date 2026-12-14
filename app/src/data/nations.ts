// PRD 11.3 / TRN-11: the 24 nations of the World Cup, their pools, ratings and colours.
import nationsFile from "./nations.json";
import type { NameStyle } from "./names";

export type PoolId = "A" | "B" | "C" | "D" | "E" | "F";

export interface Nation {
  code: string;
  name: string;
  pool: PoolId;
  /** T1..T4 within the pool (TRN-02 default fixture order). */
  poolSeed: 1 | 2 | 3 | 4;
  /** 1-100; the base for every generated attribute (PLY-05). */
  rating: number;
  primaryColor: string;
  secondaryColor: string;
  nameStyle: NameStyle;
}

export const POOLS: PoolId[] = ["A", "B", "C", "D", "E", "F"];

export const NATIONS: Nation[] = nationsFile.nations as Nation[];

export function nationByCode(code: string): Nation {
  const nation = NATIONS.find((entry) => entry.code === code);
  if (!nation) {
    throw new Error(`Unknown nation ${code}`);
  }
  return nation;
}

export function nationsInPool(pool: PoolId): Nation[] {
  return NATIONS.filter((nation) => nation.pool === pool).sort(
    (a, b) => a.poolSeed - b.poolSeed,
  );
}
