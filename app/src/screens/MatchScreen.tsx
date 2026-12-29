// PRD 11.4 (9): the match. On Android and iOS the real game runs: the Godot web export (ADR
// 0001), bundled into the app by plugins/withGodotWebAssets.js and loaded from
// file:///android_asset (Android) or the app bundle's godot folder (iOS). It receives
// match.start and answers with match.full_time. In the web preview the M0 stand-in runs, with
// a SIM RESULT button so the menus can be tried end to end.
import { useEffect, useMemo, useRef, useState } from "react";
import { Platform, StyleSheet, View } from "react-native";
import { WebView, type WebViewMessageEvent } from "react-native-webview";
import { Paths } from "expo-file-system";
import { GodotBridge } from "../bridge/GodotBridge";
import { PixelButton } from "../components/PixelButton";
import { PixelText } from "../components/PixelText";
import { simulatedMatchResult } from "../match/simResult";
import { godotSource, usesGodotEngine } from "../match/engineSource";
import { STAND_IN_ENGINE_HTML } from "../match/standInEngine";
import type {
  CommandEnvelope,
  EventEnvelope,
  MatchConfig,
  MatchResult,
} from "../types/bridge";
import { COLORS } from "../theme";

export const ENGINE_START_TIMEOUT_MS = 45000;

export function commandScript(command: CommandEnvelope): string {
  return `window.receiveCommand(${JSON.stringify(command)});true;`;
}

export interface MatchScreenProps {
  config: MatchConfig;
  onFullTime: (result: MatchResult) => void;
  onQuit: () => void;
}

export default function MatchScreen({
  config,
  onFullTime,
  onQuit,
}: MatchScreenProps) {
  const webView = useRef<WebView<object>>(null);
  const bridge = useMemo(() => new GodotBridge(), []);
  const realEngine = usesGodotEngine(Platform.OS);
  const engineSource = useMemo(
    () =>
      godotSource(Platform.OS, Platform.OS === "ios" ? Paths.bundle.uri : ""),
    [],
  );
  const [status, setStatus] = useState("LOADING THE MATCH...");
  const [ready, setReady] = useState(false);
  const [paused, setPaused] = useState(false);
  const [failed, setFailed] = useState(false);
  const finished = useRef(false);

  const send = (command: CommandEnvelope) =>
    webView.current?.injectJavaScript(commandScript(command));

  useEffect(
    () =>
      bridge.onEvent((event: EventEnvelope) => {
        if (event.type === "engine.ready") {
          setReady(true);
          setStatus("");
          webView.current?.injectJavaScript(
            commandScript({ type: "match.start", payload: config }),
          );
        } else if (event.type === "match.full_time" && !finished.current) {
          finished.current = true;
          onFullTime(event.payload as unknown as MatchResult);
        } else if (event.type === "engine.error") {
          setStatus(
            `ENGINE ERROR: ${JSON.stringify(event.payload)}`.toUpperCase(),
          );
        }
      }),
    [bridge, config, onFullTime],
  );

  useEffect(() => {
    if (ready) {
      return undefined;
    }
    const timer = setTimeout(() => setFailed(true), ENGINE_START_TIMEOUT_MS);
    return () => clearTimeout(timer);
  }, [ready]);

  const onMessage = ({ nativeEvent }: WebViewMessageEvent) => {
    try {
      bridge.receiveEvent(JSON.parse(nativeEvent.data) as EventEnvelope);
    } catch {
      // Ignore anything that is not a bridge envelope.
    }
  };

  return (
    <View style={styles.container}>
      <WebView
        ref={webView}
        source={
          realEngine
            ? { uri: engineSource.uri }
            : { html: STAND_IN_ENGINE_HTML }
        }
        allowingReadAccessToURL={engineSource.readAccess}
        originWhitelist={["*"]}
        allowFileAccess
        allowFileAccessFromFileURLs
        allowUniversalAccessFromFileURLs
        mediaPlaybackRequiresUserAction={false}
        onMessage={onMessage}
        style={styles.engine}
      />
      <View style={styles.overlay} pointerEvents="box-none">
        <PixelButton
          label={paused ? "RESUME" : "PAUSE"}
          small
          disabled={!ready}
          onPress={() => {
            send({
              type: paused ? "match.resume" : "match.pause",
              payload: null,
            });
            setPaused(!paused);
          }}
        />
        <PixelButton
          label="QUIT"
          small
          onPress={() => {
            send({ type: "match.quit", payload: null });
            onQuit();
          }}
        />
        {!realEngine && (
          <PixelButton
            label="SIM RESULT"
            small
            onPress={() => {
              if (!finished.current) {
                finished.current = true;
                onFullTime(simulatedMatchResult(config));
              }
            }}
          />
        )}
      </View>
      {(!ready || failed) && (
        <View style={styles.loading} pointerEvents="none">
          <PixelText color={failed ? COLORS.danger : COLORS.text}>
            {failed
              ? "THE MATCH ENGINE DID NOT START. QUIT AND TRY AGAIN."
              : status}
          </PixelText>
        </View>
      )}
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: COLORS.background },
  engine: { flex: 1, backgroundColor: COLORS.background },
  // Top left: clear of the joystick (bottom left), the scoreboard (top centre) and SUBS (top right).
  overlay: {
    position: "absolute",
    left: 8,
    top: 8,
    flexDirection: "row",
    gap: 6,
  },
  loading: {
    position: "absolute",
    top: 0,
    left: 0,
    right: 0,
    bottom: 0,
    alignItems: "center",
    justifyContent: "center",
    backgroundColor: COLORS.background,
  },
});
