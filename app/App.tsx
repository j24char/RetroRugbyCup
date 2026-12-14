import { useEffect, useState } from "react";
import { Pressable, StyleSheet, Text, View } from "react-native";
import { StatusBar } from "expo-status-bar";
import * as ScreenOrientation from "expo-screen-orientation";
import { WebView, WebViewMessageEvent } from "react-native-webview";
import { GodotBridge } from "./src/bridge/GodotBridge";
import type { MatchConfig } from "./src/types/bridge";

const bridge = new GodotBridge();

const helloConfig: MatchConfig = {
  seed: 1,
  mode: "exhibition",
  matchType: "friendly",
  halfLengthSeconds: 180,
  difficulty: "normal",
  userSide: "home",
  home: {
    id: "home",
    name: "Auckland",
    nationCode: "NZ",
    primaryColor: "#16213E",
    secondaryColor: "#FFFFFF",
    starters: [],
    bench: [],
    primaryKickerId: "home-10",
  },
  away: {
    id: "away",
    name: "Sydney",
    nationCode: "AU",
    primaryColor: "#D8A52B",
    secondaryColor: "#FFFFFF",
    starters: [],
    bench: [],
    primaryKickerId: "away-10",
  },
};

const godotHtml = `
<!doctype html><html><body style="margin:0;background:#2f8f46;overflow:hidden">
<canvas id="pitch" style="width:100vw;height:100vh"></canvas>
<script>
const canvas=document.getElementById('pitch'),ctx=canvas.getContext('2d');
let paused=false,home='Auckland',away='Sydney',x=120,dir=1;
function send(type,payload){window.ReactNativeWebView.postMessage(JSON.stringify({type,payload}))}
function resize(){canvas.width=innerWidth;canvas.height=innerHeight}
addEventListener('resize',resize);resize();
function loop(){
 if(!paused){x+=dir*2;if(x>canvas.width-30||x<30)dir=-dir}
 ctx.fillStyle='#2f8f46';ctx.fillRect(0,0,canvas.width,canvas.height);
 ctx.strokeStyle='#f4f1dc';ctx.lineWidth=3;
 ctx.beginPath();ctx.moveTo(canvas.width/2,0);ctx.lineTo(canvas.width/2,canvas.height);ctx.stroke();
 ctx.setLineDash([12,12]);ctx.beginPath();ctx.moveTo(canvas.width*0.4,0);ctx.lineTo(canvas.width*0.4,canvas.height);ctx.stroke();
 ctx.setLineDash([]);ctx.fillStyle='#f4f1dc';ctx.font='18px monospace';ctx.fillText(home+' vs '+away,16,28);
 ctx.beginPath();ctx.arc(x,canvas.height/2,12,0,Math.PI*2);ctx.fillStyle='#c85b35';ctx.fill();
 requestAnimationFrame(loop)
}
loop();send('engine.ready',{version:'godot-html5-m0'});
window.receiveCommand=(message)=>{const c=typeof message==='string'?JSON.parse(message):message;
 if(c.type==='match.start'){home=c.payload.home.name;away=c.payload.away.name;send('match.stats',{possession:{home:50,away:50},territory:{home:50,away:50}})}
 if(c.type==='match.pause')paused=true;
 if(c.type==='match.resume')paused=false;
};
</script></body></html>`;

export default function App() {
  const [status, setStatus] = useState("Waiting for engine");
  const [initialCommand, setInitialCommand] = useState<Record<
    string,
    unknown
  > | null>(null);
  const [engineKey, setEngineKey] = useState(0);

  useEffect(() => {
    void ScreenOrientation.lockAsync(
      ScreenOrientation.OrientationLock.LANDSCAPE,
    );
  }, []);

  const onMessage = ({ nativeEvent }: WebViewMessageEvent) => {
    const event = JSON.parse(nativeEvent.data) as {
      type: "engine.ready" | "match.stats";
      payload: Record<string, unknown>;
    };
    bridge.receiveEvent(event);
  };

  useEffect(() => {
    bridge.onEvent((event) => {
      if (event.type === "engine.ready")
        setStatus(`Ready: ${String(event.payload.version)}`);
      if (event.type === "match.stats")
        setStatus("Match started: dummy stats received");
    });
  }, []);

  const send = (
    type: "match.start" | "match.pause" | "match.resume",
    payload: MatchConfig | null = null,
  ) => {
    const command = payload ? { type, payload } : { type, payload: null };
    setInitialCommand(command);
    setEngineKey((value) => value + 1);
  };

  return (
    <View style={styles.container}>
      <View style={styles.toolbar}>
        <Text style={styles.status}>{status}</Text>
        <Pressable
          style={styles.button}
          onPress={() => send("match.start", helloConfig)}
        >
          <Text>Start</Text>
        </Pressable>
        <Pressable style={styles.button} onPress={() => send("match.pause")}>
          <Text>Pause</Text>
        </Pressable>
        <Pressable style={styles.button} onPress={() => send("match.resume")}>
          <Text>Resume</Text>
        </Pressable>
      </View>
      <WebView
        key={engineKey}
        source={{
          html: godotHtml.replace(
            "</script></body></html>",
            `window.initialCommand=${JSON.stringify(initialCommand ?? null)};if(window.initialCommand)window.receiveCommand(window.initialCommand);</script></body></html>`,
          ),
        }}
        onMessage={onMessage}
        style={styles.engine}
      />
      <StatusBar style="light" />
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: "#101820" },
  toolbar: {
    height: 52,
    flexDirection: "row",
    alignItems: "center",
    paddingHorizontal: 12,
    gap: 8,
  },
  status: { flex: 1, color: "#FFFFFF", fontSize: 14 },
  button: {
    paddingHorizontal: 12,
    paddingVertical: 8,
    backgroundColor: "#F4F1DC",
    borderRadius: 4,
  },
  engine: { flex: 1 },
});
