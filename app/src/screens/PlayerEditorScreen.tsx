// PLY-04: rename any player (max 16 letters, simple blocklist) and change his look. Attributes
// cannot be edited.
import { useState } from "react";
import { StyleSheet, TextInput, View } from "react-native";
import { OptionRow } from "../components/OptionRow";
import { PixelButton } from "../components/PixelButton";
import { PixelText } from "../components/PixelText";
import { PlayerPortrait } from "../components/PlayerPortrait";
import { ScreenFrame } from "../components/ScreenFrame";
import { NAME_MAX_LENGTH } from "../data/names";
import {
  cycleAppearance,
  checkName,
  type AppearanceKey,
  type PlayerOverride,
} from "../data/overrides";
import type { SquadPlayer } from "../data/squads";
import { COLORS, FONT_FAMILY, FONT_SIZES } from "../theme";

export interface PlayerEditorProps {
  player: SquadPlayer;
  onSave: (change: PlayerOverride) => void;
  onReset: () => void;
  onBack: () => void;
}

const LOOKS: { key: AppearanceKey; label: string }[] = [
  { key: "skinTone", label: "SKIN" },
  { key: "hairStyle", label: "HAIR STYLE" },
  { key: "hairColor", label: "HAIR COLOUR" },
  { key: "facialHair", label: "FACIAL HAIR" },
];

export default function PlayerEditorScreen({
  player,
  onSave,
  onReset,
  onBack,
}: PlayerEditorProps) {
  const [name, setName] = useState(player.name);
  const [look, setLook] = useState({
    skinTone: player.skinTone,
    hairStyle: player.hairStyle,
    hairColor: player.hairColor,
    facialHair: player.facialHair,
  });
  const check = checkName(name);
  return (
    <ScreenFrame
      title="EDIT PLAYER"
      onBack={onBack}
      action={
        <PixelButton
          label="SAVE"
          small
          disabled={!check.ok}
          onPress={() => check.ok && onSave({ name: check.name, ...look })}
        />
      }
    >
      <View style={styles.top}>
        <PlayerPortrait {...look} size={96} />
        <View style={styles.nameBox}>
          <PixelText size="small" color={COLORS.muted}>
            NAME ({NAME_MAX_LENGTH} MAX)
          </PixelText>
          <TextInput
            value={name}
            onChangeText={setName}
            maxLength={NAME_MAX_LENGTH}
            autoCorrect={false}
            style={styles.input}
            accessibilityLabel="Player name"
          />
          <PixelText
            size="small"
            color={check.ok ? COLORS.muted : COLORS.danger}
          >
            {check.ok ? "ATTRIBUTES CANNOT BE CHANGED" : check.reason}
          </PixelText>
        </View>
      </View>
      {LOOKS.map(({ key, label }) => (
        <OptionRow
          key={key}
          label={label}
          value={0}
          onChange={(step: number) =>
            setLook((current) => ({
              ...current,
              [key]: cycleAppearance(key, current[key], step as 1 | -1),
            }))
          }
          options={[
            { value: -1, label: "<" },
            { value: 0, label: String(look[key]) },
            { value: 1, label: ">" },
          ]}
        />
      ))}
      <PixelButton label="RESET TO DEFAULT" small onPress={onReset} />
    </ScreenFrame>
  );
}

const styles = StyleSheet.create({
  top: { flexDirection: "row", gap: 20, alignItems: "center" },
  nameBox: { flex: 1, gap: 8 },
  input: {
    fontFamily: FONT_FAMILY,
    fontSize: FONT_SIZES.button,
    color: COLORS.text,
    borderWidth: 2,
    borderColor: COLORS.panelBorder,
    backgroundColor: COLORS.panel,
    paddingHorizontal: 10,
    paddingVertical: 8,
  },
});
