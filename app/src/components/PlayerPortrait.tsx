// PLY-04 avatar preview: a small pixel head in the same colours Godot uses
// (player_sprite_factory.gd). Godot draws 3 hair styles and 2 kinds of facial hair, so the
// 8 hair styles and 3 facial-hair options map onto them the same way the game does.
import { StyleSheet, View } from "react-native";

export const SKIN_COLORS = [
  "#F5C9A1",
  "#CF9469",
  "#A36B4A",
  "#734730",
  "#4D3024",
  "#2B1C17",
];
export const HAIR_COLORS = [
  "#140F0D",
  "#301C12",
  "#57301A",
  "#7A381A",
  "#C79947",
  "#E0C282",
  "#787A7D",
  "#9E3021",
];

// 8 x 8 pixel masks: H hair, S skin, E eye, B beard / facial hair, . empty.
const BASE = [
  "..HHHH..",
  ".HSSSSH.",
  ".SSSSSS.",
  ".SESSES.",
  ".SSSSSS.",
  ".SSSSSS.",
  "..SSSS..",
  "...SS...",
];
const HAIR_STYLES = [
  // 1: short crop
  ["..HHHH..", ".HHHHHH.", ".HSSSSH."],
  // 2: long, over the ears
  [".HHHHHH.", "HHHHHHHH", "HHSSSSHH", "HSESSESH", "HSSSSSSH"],
  // 3: shaved / very short
  ["........", "..HHHH..", ".SSSSSS."],
];
const FACIAL = [
  [],
  // moustache
  [[5, "..BBBB.."]],
  // full beard
  [
    [5, ".BSSSSB."],
    [6, "..BBBB.."],
    [7, "...BB..."],
  ],
] as const;

export function hairStyleIndex(hairStyle: number): number {
  return (((hairStyle - 1) % 3) + 3) % 3;
}

export function facialHairIndex(facialHair: number): number {
  return facialHair === 0 ? 0 : ((((facialHair - 1) % 2) + 2) % 2) + 1;
}

export function portraitRows(hairStyle: number, facialHair: number): string[] {
  const rows = [...BASE];
  HAIR_STYLES[hairStyleIndex(hairStyle)].forEach((row, index) => {
    rows[index] = row;
  });
  for (const [index, row] of FACIAL[facialHairIndex(facialHair)]) {
    rows[index] = row;
  }
  return rows;
}

export interface PlayerPortraitProps {
  skinTone: number;
  hairStyle: number;
  hairColor: number;
  facialHair: number;
  size?: number;
}

export function PlayerPortrait({
  skinTone,
  hairStyle,
  hairColor,
  facialHair,
  size = 64,
}: PlayerPortraitProps) {
  const pixel = size / 8;
  const colors: Record<string, string> = {
    H: HAIR_COLORS[hairColor] ?? HAIR_COLORS[0],
    B: HAIR_COLORS[hairColor] ?? HAIR_COLORS[0],
    S: SKIN_COLORS[skinTone] ?? SKIN_COLORS[0],
    E: "#101010",
  };
  return (
    <View style={[styles.frame, { width: size, height: size }]}>
      {portraitRows(hairStyle, facialHair).map((row, y) => (
        <View key={y} style={styles.row}>
          {row.split("").map((cell, x) => (
            <View
              key={x}
              style={{
                width: pixel,
                height: pixel,
                backgroundColor: colors[cell] ?? "transparent",
              }}
            />
          ))}
        </View>
      ))}
    </View>
  );
}

const styles = StyleSheet.create({
  frame: { backgroundColor: "#2E4A6B" },
  row: { flexDirection: "row" },
});
