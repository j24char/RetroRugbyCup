// PRD 11.4 (9): the match view. Today it hosts the M0 stand-in engine in a WebView; the
// bridge commands are the same ones the Godot export will receive.
import { useEffect, useMemo, useRef, useState } from "react";
import { StyleSheet, View } from "react-native";
import { WebView, type WebViewMessageEvent } from "react-native-webview";
import { GodotBridge } from "../bridge/GodotBridge";
import { PixelButton } from "../components/PixelButton";
import { PixelText } from "../components/PixelText";
import { STAND_IN_ENGINE_HTML } from "../match/standInEngine";
import type {
  CommandEnvelope,
  EventEnvelope,
  MatchConfig,
} from "../types/bridge";
import { COLORS } from "../theme";

export function commandScript(command: CommandEnvelope): string {
  return `window.receiveCommand(${JSON.stringify(command)});true;`;
}

export interface MatchScreenProps {
  config: MatchConfig;
  onQuit: () => void;
}

export default function MatchScreen({ config, onQuit }: MatchScreenProps) {
  const webView = useRef<WebView<object>>(null);
  const bridge = useMemo(() => new GodotBridge(), []);
  const [status, setStatus] = useState("LOADING ENGINE...");
  const [paused, setPaused] = useState(false);

  const send = (command: CommandEnvelope) =>
    webView.current?.injectJavaScript(commandScript(command));

  useEffect(
    () =>
      bridge.onEvent((event: EventEnvelope) => {
        if (event.type === "engine.ready") {
          setStatus("ENGINE READY");
          webView.current?.injectJavaScript(
            commandScript({ type: "match.start", payload: config }),
          );
        }
        if (event.type === "match.stats") {
          setStatus(
            `${config.home.name.toUpperCase()} V ${config.away.name.toUpperCase()}`,
          );
        }
      }),
    [bridge, config],
  );

  const onMessage = ({ nativeEvent }: WebViewMessageEvent) => {
    bridge.receiveEvent(JSON.parse(nativeEvent.data) as EventEnvelope);
  };

  return (
    <View style={styles.container}>
      <View style={styles.toolbar}>
        <PixelText size="small" style={styles.status}>
          {status}
        </PixelText>
        <PixelButton
          label={paused ? "RESUME" : "PAUSE"}
          small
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
      </View>
      <WebView
        ref={webView}
        source={{ html: STAND_IN_ENGINE_HTML }}
        onMessage={onMessage}
        style={styles.engine}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: COLORS.background },
  toolbar: {
    height: 48,
    flexDirection: "row",
    alignItems: "center",
    paddingHorizontal: 12,
    gap: 8,
  },
  status: { flex: 1 },
  engine: { flex: 1 },
});
