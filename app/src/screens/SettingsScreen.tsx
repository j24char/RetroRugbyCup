// PRD 11.4 (12): settings. Music first; SFX, haptics, control size, left-handed and
// assistedRollAway join as those features land.
import { OptionRow } from "../components/OptionRow";
import { PixelText } from "../components/PixelText";
import { ScreenFrame } from "../components/ScreenFrame";
import type { Settings } from "../state/save";
import { COLORS } from "../theme";

export interface SettingsProps {
  settings: Settings;
  onChange: (settings: Settings) => void;
  onBack: () => void;
}

export default function SettingsScreen({
  settings,
  onChange,
  onBack,
}: SettingsProps) {
  return (
    <ScreenFrame title="SETTINGS" onBack={onBack}>
      <OptionRow
        label="MUSIC"
        value={settings.musicOn}
        onChange={(musicOn) => onChange({ ...settings, musicOn })}
        options={[
          { value: true, label: "ON" },
          { value: false, label: "OFF" },
        ]}
      />
      <PixelText size="small" color={COLORS.muted}>
        SOUND EFFECTS, HAPTICS AND CONTROL OPTIONS ARRIVE WITH LATER UPDATES.
      </PixelText>
    </ScreenFrame>
  );
}
