// PRD 11.3 tournament constants (TRN-03, FAT-02).

/** TRN-03 competition points per match. */
export const WIN_POINTS = 4;
export const DRAW_POINTS = 2;
export const LOSS_POINTS = 0;
/** [ASSUMPTION: 4+] Either team scoring this many tries earns +1. */
export const TRY_BONUS_TRIES = 4;
/** Losing by this many points or fewer earns +1 (losing team only, not a draw). */
export const LOSING_BONUS_MARGIN = 7;
export const BONUS_POINT = 1;

/** FAT-02: share of fatigue recovered before the next tournament round. */
export const REST_RECOVERY = 0.6;

/** TRN-02 default pool order for seeds T1..T4: [home, away] per round. */
export const POOL_ROUNDS: [number, number][][] = [
  [
    [1, 2],
    [3, 4],
  ],
  [
    [1, 3],
    [2, 4],
  ],
  [
    [1, 4],
    [2, 3],
  ],
];

/** Fixture rounds in playing order: pool rounds 1-3, then the knockouts. */
export const ROUND_R16 = 4;
export const ROUND_QF = 5;
export const ROUND_SF = 6;
export const ROUND_FINALS = 7;

/** Default match settings for a World Cup game (Pre-match can change them). */
export const DEFAULT_WORLD_CUP_HALF_SECONDS = 180;
