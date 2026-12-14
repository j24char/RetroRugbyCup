// Teams: every nation, by pool; tap one to see its squad.
import { PixelText } from "../components/PixelText";
import { NationGrid } from "../components/NationGrid";
import { ScreenFrame } from "../components/ScreenFrame";
import { COLORS } from "../theme";

export default function TeamsScreen({
  onOpen,
  onBack,
}: {
  onOpen: (nationCode: string) => void;
  onBack: () => void;
}) {
  return (
    <ScreenFrame title="TEAMS" onBack={onBack}>
      <PixelText size="small" color={COLORS.muted}>
        TAP A NATION TO VIEW ITS SQUAD. NUMBERS ARE TEAM RATINGS.
      </PixelText>
      <NationGrid onSelect={(nation) => onOpen(nation.code)} />
    </ScreenFrame>
  );
}
