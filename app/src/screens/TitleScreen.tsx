// The first screen: the title art over the menu music; tap anywhere to continue.
import { useEffect, useState } from "react";
import { Image, Pressable, StyleSheet } from "react-native";
import { PixelText } from "../components/PixelText";
import { COLORS } from "../theme";

// eslint-disable-next-line @typescript-eslint/no-require-imports
const TITLE_IMAGE = require("../../assets/TitleScreen.png");

export const PRESS_START_BLINK_MS = 600;

export default function TitleScreen({ onStart }: { onStart: () => void }) {
  const [visible, setVisible] = useState(true);

  useEffect(() => {
    const timer = setInterval(
      () => setVisible((value) => !value),
      PRESS_START_BLINK_MS,
    );
    return () => clearInterval(timer);
  }, []);

  return (
    <Pressable
      style={styles.screen}
      onPress={onStart}
      accessibilityRole="button"
      accessibilityLabel="Press start"
    >
      <Image source={TITLE_IMAGE} style={styles.image} resizeMode="contain" />
      <PixelText
        size="heading"
        color={COLORS.accent}
        style={[styles.prompt, !visible && styles.hidden]}
      >
        PRESS START
      </PixelText>
      <PixelText size="small" color={COLORS.muted} style={styles.footer}>
        RETRO RUGBY CUP
      </PixelText>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  screen: {
    flex: 1,
    backgroundColor: COLORS.background,
    alignItems: "center",
    justifyContent: "center",
    paddingVertical: 16,
  },
  image: { flex: 1, width: "80%", maxHeight: "78%" },
  prompt: { marginTop: 8 },
  hidden: { opacity: 0 },
  footer: { marginTop: 8 },
});
