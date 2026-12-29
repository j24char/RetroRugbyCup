// PRD 11.2 (SQD-01..04): the user's starting 15, the 8 replacements and the goal kicker.
import { nationByCode } from "../data/nations";
import { STARTERS, generateSquad, type SquadPlayer } from "../data/squads";
import type { Lineup, SquadCondition } from "./types";

export function defaultLineup(nationCode: string): Lineup {
  const squad = generateSquad(nationByCode(nationCode));
  return {
    starters: squad.players.slice(0, STARTERS).map((player) => player.id),
    bench: squad.players.slice(STARTERS).map((player) => player.id),
    kickerId: squad.primaryKickerId,
  };
}

/** Swaps two players anywhere in the lineup (starter <-> starter, starter <-> replacement...). */
export function swapPlayers(
  lineup: Lineup,
  first: string,
  second: string,
): Lineup {
  const order = [...lineup.starters, ...lineup.bench];
  const a = order.indexOf(first);
  const b = order.indexOf(second);
  if (a < 0 || b < 0 || a === b) {
    return lineup;
  }
  [order[a], order[b]] = [order[b], order[a]];
  const starters = order.slice(0, STARTERS);
  const kickerId = starters.includes(lineup.kickerId)
    ? lineup.kickerId
    : starters[9];
  return { starters, bench: order.slice(STARTERS), kickerId };
}

/** SQD-01: any starter can be the primary goal kicker. */
export function setKicker(lineup: Lineup, playerId: string): Lineup {
  return lineup.starters.includes(playerId)
    ? { ...lineup, kickerId: playerId }
    : lineup;
}

export function isInjured(
  condition: Record<string, SquadCondition>,
  playerId: string,
): boolean {
  return (condition[playerId]?.injuredMatchesRemaining ?? 0) > 0;
}

export interface CheckedLineup {
  lineup: Lineup;
  warnings: string[];
}

/**
 * SQD-02: injured players cannot be selected. Each injured starter is replaced by the fit
 * replacement who covers his position (or the fittest other replacement); injured
 * replacements move to the end of the bench. Returns the fixed lineup and what changed.
 */
export function checkLineup(
  lineup: Lineup,
  condition: Record<string, SquadCondition>,
  players: SquadPlayer[],
): CheckedLineup {
  const byId = new Map(players.map((player) => [player.id, player]));
  const warnings: string[] = [];
  let current = lineup;
  current.starters.forEach((starterId, index) => {
    if (!isInjured(condition, starterId)) {
      return;
    }
    const position = index + 1;
    const fit = current.bench.filter((id) => !isInjured(condition, id));
    const fittest = (ids: string[]) =>
      [...ids].sort(
        (a, b) => (condition[a]?.fatigue ?? 0) - (condition[b]?.fatigue ?? 0),
      )[0];
    const sameRole = fit.filter((id) => byId.get(id)?.position === position);
    const replacement = fittest(sameRole.length > 0 ? sameRole : fit);
    if (replacement) {
      current = swapPlayers(current, starterId, replacement);
      warnings.push(
        `${byId.get(starterId)?.name ?? starterId} is injured: ${byId.get(replacement)?.name ?? replacement} starts`,
      );
    } else {
      warnings.push(
        `${byId.get(starterId)?.name ?? starterId} is injured and no fit replacement is left`,
      );
    }
  });
  const fitBench = current.bench.filter((id) => !isInjured(condition, id));
  const injuredBench = current.bench.filter((id) => isInjured(condition, id));
  current = { ...current, bench: [...fitBench, ...injuredBench] };
  if (!current.starters.includes(current.kickerId)) {
    current = { ...current, kickerId: current.starters[9] };
    warnings.push("The goal kicker is not starting: the 10 kicks");
  }
  return { lineup: current, warnings };
}
