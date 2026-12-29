// TRN-03: competition points for one team in one match.
import {
  BONUS_POINT,
  DRAW_POINTS,
  LOSING_BONUS_MARGIN,
  LOSS_POINTS,
  TRY_BONUS_TRIES,
  WIN_POINTS,
} from "./constants";

export interface MatchPoints {
  points: number;
  win: boolean;
  draw: boolean;
  loss: boolean;
  tryBonus: boolean;
  losingBonus: boolean;
}

export function matchPoints(
  scoreFor: number,
  scoreAgainst: number,
  triesFor: number,
): MatchPoints {
  const win = scoreFor > scoreAgainst;
  const draw = scoreFor === scoreAgainst;
  const loss = !win && !draw;
  const tryBonus = triesFor >= TRY_BONUS_TRIES;
  const losingBonus = loss && scoreAgainst - scoreFor <= LOSING_BONUS_MARGIN;
  const base = win ? WIN_POINTS : draw ? DRAW_POINTS : LOSS_POINTS;
  return {
    points:
      base + (tryBonus ? BONUS_POINT : 0) + (losingBonus ? BONUS_POINT : 0),
    win,
    draw,
    loss,
    tryBonus,
    losingBonus,
  };
}
