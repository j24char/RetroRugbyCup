// AUD-01: the menu music loop. It plays while `playing` is true and pauses otherwise
// (in a match, or when music is switched off in Settings).
import { useEffect } from "react";
import { setAudioModeAsync, useAudioPlayer } from "expo-audio";

// eslint-disable-next-line @typescript-eslint/no-require-imports
const MENU_TUNE = require("../../assets/audio/bgnd_tune.mp3");

export const MENU_MUSIC_VOLUME = 0.6;

export function useMenuMusic(playing: boolean): void {
  const player = useAudioPlayer(MENU_TUNE);

  useEffect(() => {
    // Respect the phone's silent switch on iOS; keep music off when the app is in the background.
    void setAudioModeAsync({
      playsInSilentMode: false,
      shouldPlayInBackground: false,
    });
  }, []);

  useEffect(() => {
    player.loop = true;
    player.volume = MENU_MUSIC_VOLUME;
    if (playing) {
      player.play();
    } else {
      player.pause();
    }
  }, [player, playing]);
}
