// A small stack navigator for the menus (no extra native modules needed).
import type { MatchConfig } from "../types/bridge";
import type { MatchRecord } from "./stats";

export type MatchKind = "exhibition" | "worldCup";

export type Route =
  | { name: "title" }
  | { name: "menu" }
  | { name: "newGame" }
  | { name: "exhibition" }
  | { name: "nationSelect" }
  | { name: "worldCupHub" }
  | { name: "pools" }
  | { name: "bracket" }
  | { name: "lineup"; kind: MatchKind }
  | { name: "editPlayer"; playerId: string }
  | { name: "preMatch"; kind: MatchKind }
  | {
      name: "match";
      kind: MatchKind;
      config: MatchConfig;
      idMap: Record<string, string>;
      fixtureId?: string;
    }
  | {
      name: "postMatch";
      kind: MatchKind;
      record: MatchRecord;
      headline?: string;
    }
  | { name: "teams" }
  | { name: "roster"; nationCode: string }
  | { name: "stats" }
  | { name: "settings" };

export type NavAction =
  | { type: "push"; route: Route }
  | { type: "back" }
  | { type: "reset"; routes: Route[] };

export const INITIAL_STACK: Route[] = [{ name: "title" }];

export function navReducer(stack: Route[], action: NavAction): Route[] {
  switch (action.type) {
    case "push":
      return [...stack, action.route];
    case "back":
      // The title screen is the floor; the main menu never goes back to it.
      return stack.length > 1 && stack[stack.length - 2].name !== "title"
        ? stack.slice(0, -1)
        : stack;
    case "reset":
      return action.routes.length > 0 ? action.routes : INITIAL_STACK;
  }
}

export function currentRoute(stack: Route[]): Route {
  return stack[stack.length - 1];
}

/** Menu music plays everywhere except during a match. */
export function musicWanted(route: Route, musicOn: boolean): boolean {
  return musicOn && route.name !== "match";
}
