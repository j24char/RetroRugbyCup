import {
  Pressable,
  StyleSheet,
  type StyleProp,
  type ViewStyle,
} from "react-native";
import { COLORS } from "../theme";
import { PixelText } from "./PixelText";

export interface PixelButtonProps {
  label: string;
  onPress: () => void;
  disabled?: boolean;
  selected?: boolean;
  small?: boolean;
  style?: StyleProp<ViewStyle>;
}

export function PixelButton({
  label,
  onPress,
  disabled = false,
  selected = false,
  small = false,
  style,
}: PixelButtonProps) {
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityState={{ disabled, selected }}
      disabled={disabled}
      onPress={onPress}
      style={({ pressed }) => [
        styles.button,
        small && styles.small,
        selected && styles.selected,
        disabled && styles.disabled,
        pressed && !disabled && styles.pressed,
        style,
      ]}
    >
      <PixelText
        size={small ? "body" : "button"}
        color={
          disabled ? COLORS.muted : selected ? COLORS.background : COLORS.text
        }
      >
        {label}
      </PixelText>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  button: {
    borderWidth: 3,
    borderColor: COLORS.panelBorder,
    backgroundColor: COLORS.panel,
    paddingVertical: 10,
    paddingHorizontal: 16,
    alignItems: "center",
  },
  small: { paddingVertical: 6, paddingHorizontal: 10, borderWidth: 2 },
  selected: { backgroundColor: COLORS.accent },
  disabled: { borderColor: COLORS.disabled },
  pressed: { opacity: 0.7 },
});
