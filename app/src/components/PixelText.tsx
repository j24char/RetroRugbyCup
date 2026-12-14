import { StyleSheet, Text, type TextProps } from "react-native";
import { COLORS, FONT_FAMILY, FONT_SIZES, LINE_HEIGHT_FACTOR } from "../theme";

export interface PixelTextProps extends TextProps {
  size?: keyof typeof FONT_SIZES;
  color?: string;
}

/** Every piece of text in the app goes through this so it uses Press Start 2P. */
export function PixelText({
  size = "body",
  color = COLORS.text,
  style,
  ...rest
}: PixelTextProps) {
  const fontSize = FONT_SIZES[size];
  return (
    <Text
      {...rest}
      style={[
        styles.base,
        {
          fontSize,
          lineHeight: Math.round(fontSize * LINE_HEIGHT_FACTOR),
          color,
        },
        style,
      ]}
    />
  );
}

const styles = StyleSheet.create({
  base: { fontFamily: FONT_FAMILY },
});
