import type { ReactNode } from "react";
import { ScrollView, StyleSheet, View } from "react-native";
import { COLORS } from "../theme";
import { PixelButton } from "./PixelButton";
import { PixelText } from "./PixelText";

export interface ScreenFrameProps {
  title: string;
  onBack?: () => void;
  children: ReactNode;
  scroll?: boolean;
  /** Optional main action shown at the right of the title bar (always on screen). */
  action?: ReactNode;
}

/** Common menu layout: a title bar with BACK, then the screen's content. */
export function ScreenFrame({
  title,
  onBack,
  children,
  scroll = true,
  action,
}: ScreenFrameProps) {
  return (
    <View style={styles.screen}>
      <View style={styles.header}>
        {onBack ? (
          <PixelButton label="< BACK" small onPress={onBack} />
        ) : (
          <View style={styles.spacer} />
        )}
        <PixelText size="heading" color={COLORS.accent} style={styles.title}>
          {title}
        </PixelText>
        {action ?? <View style={styles.spacer} />}
      </View>
      {scroll ? (
        <ScrollView contentContainerStyle={styles.content}>
          {children}
        </ScrollView>
      ) : (
        <View style={[styles.content, styles.fill]}>{children}</View>
      )}
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: COLORS.background },
  header: {
    flexDirection: "row",
    alignItems: "center",
    paddingHorizontal: 16,
    paddingTop: 12,
    paddingBottom: 8,
    gap: 12,
  },
  title: { flex: 1, textAlign: "center" },
  spacer: { width: 96 },
  content: { paddingHorizontal: 24, paddingBottom: 24, gap: 12 },
  fill: { flex: 1 },
});
