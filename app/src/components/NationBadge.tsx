import { StyleSheet, View } from "react-native";
import type { Nation } from "../data/nations";

/** A two-colour swatch in the nation's primary / secondary colours (TRN-11). */
export function NationBadge({
  nation,
  size = 16,
}: {
  nation: Nation;
  size?: number;
}) {
  return (
    <View style={[styles.badge, { width: size, height: size }]}>
      <View style={[styles.half, { backgroundColor: nation.primaryColor }]} />
      <View style={[styles.half, { backgroundColor: nation.secondaryColor }]} />
    </View>
  );
}

const styles = StyleSheet.create({
  badge: { flexDirection: "row", borderWidth: 1, borderColor: "#000000" },
  half: { flex: 1 },
});
