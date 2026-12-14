// M0 stand-in for the Godot web export: a canvas pitch that speaks the bridge protocol
// (engine.ready, match.start, match.pause, match.resume, match.stats). It draws no text: the
// team names show in the app's toolbar in Press Start 2P. It is replaced by the
// real Godot HTML5 export (ADR 0001) without changing MatchScreen.
export const STAND_IN_ENGINE_HTML = `
<!doctype html><html><body style="margin:0;background:#2f8f46;overflow:hidden">
<canvas id="pitch" style="width:100vw;height:100vh"></canvas>
<script>
const canvas=document.getElementById('pitch'),ctx=canvas.getContext('2d');
let paused=false,home='',away='',x=120,dir=1;
function send(type,payload){window.ReactNativeWebView.postMessage(JSON.stringify({type,payload}))}
function resize(){canvas.width=innerWidth;canvas.height=innerHeight}
addEventListener('resize',resize);resize();
function loop(){
 if(!paused){x+=dir*2;if(x>canvas.width-30||x<30)dir=-dir}
 ctx.fillStyle='#2f8f46';ctx.fillRect(0,0,canvas.width,canvas.height);
 ctx.strokeStyle='#f4f1dc';ctx.lineWidth=3;
 ctx.beginPath();ctx.moveTo(canvas.width/2,0);ctx.lineTo(canvas.width/2,canvas.height);ctx.stroke();
 ctx.setLineDash([12,12]);ctx.beginPath();ctx.moveTo(canvas.width*0.4,0);ctx.lineTo(canvas.width*0.4,canvas.height);ctx.stroke();
 ctx.setLineDash([]);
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
