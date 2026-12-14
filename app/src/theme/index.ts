// Shared look for the app's menus: Press Start 2P everywhere, retro navy and gold.
export const FONT_FAMILY = "PressStart2P";

export const COLORS = {
  background: "#101820",
  panel: "#1B2A41",
  panelBorder: "#F2B820",
  text: "#F4F1DC",
  muted: "#9AA3B8",
  accent: "#F2B820",
  title: "#0B4BAA",
  danger: "#E0533D",
  disabled: "#4A5568",
} as const;

export const FONT_SIZES = {
  small: 8,
  body: 10,
  button: 12,
  heading: 16,
  title: 22,
} as const;

/** Press Start 2P is a pixel font: keep line height generous so glyphs never clip. */
export const LINE_HEIGHT_FACTOR = 1.6;
