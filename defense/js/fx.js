/* Camp Survivor: Defense — post-processing (no libraries, plain WebGL1).
   The game still draws to #cv; this copies each frame to a GPU texture and adds bloom (glow on fire, spells,
   orbs and lightning), colour grading (warmer day, cooler night) and a soft vignette. Falls back to the plain
   canvas if WebGL is missing or the frame rate drops. Toggle: O key or the settings checkbox. */
const GFX_KEY='csd-gfx';
const GFX={on:false,gl:null,cv:null,ok:false,slow:0,night:0,t:0};
function gfxPref(){let v=null;try{v=localStorage.getItem(GFX_KEY);}catch(_){}if(v==='on')return true;if(v==='off')return false;
  return true}
function gfxInit(){if(GFX.ok)return true;const c=document.createElement('canvas');c.id='fxcv';c.setAttribute('aria-hidden','true');
  const gl=c.getContext('webgl',{alpha:false,antialias:false,premultipliedAlpha:false,preserveDrawingBuffer:false});if(!gl)return false;
  const V='attribute vec2 p;varying vec2 v;void main(){v=p*.5+.5;gl_Position=vec4(p,0.,1.);}';
  const sh=(t,s)=>{const o=gl.createShader(t);gl.shaderSource(o,s);gl.compileShader(o);if(!gl.getShaderParameter(o,gl.COMPILE_STATUS))throw new Error(gl.getShaderInfoLog(o));return o;};
  const prog=f=>{const p=gl.createProgram();gl.attachShader(p,sh(gl.VERTEX_SHADER,V));gl.attachShader(p,sh(gl.FRAGMENT_SHADER,'precision mediump float;varying vec2 v;'+f));gl.bindAttribLocation(p,0,'p');gl.linkProgram(p);
    if(!gl.getProgramParameter(p,gl.LINK_STATUS))throw new Error('link');const u={};const n=gl.getProgramParameter(p,gl.ACTIVE_UNIFORMS);for(let i=0;i<n;i++){const a=gl.getActiveUniform(p,i);u[a.name]=gl.getUniformLocation(p,a.name);}return {p,u};};
  try{
    GFX.bright=prog('uniform sampler2D t;uniform float th;void main(){vec3 c=texture2D(t,v).rgb;float l=max(max(c.r,c.g),c.b);gl_FragColor=vec4(c*smoothstep(th,th+.25,l),1.);}');
    GFX.blur=prog('uniform sampler2D t;uniform vec2 d;void main(){vec3 s=texture2D(t,v).rgb*.227;s+=texture2D(t,v+d*1.385).rgb*.316;s+=texture2D(t,v-d*1.385).rgb*.316;s+=texture2D(t,v+d*3.23).rgb*.07;s+=texture2D(t,v-d*3.23).rgb*.07;gl_FragColor=vec4(s,1.);}');
    GFX.comp=prog('uniform sampler2D t;uniform sampler2D b;uniform float nt;uniform float bs;uniform vec2 rs;void main(){vec3 c=texture2D(t,v).rgb;vec3 bl=texture2D(b,v).rgb;'+
      'vec3 day=pow(c,vec3(.96))*vec3(1.03,1.01,.97);vec3 ni=c*vec3(.9,.96,1.1);float l=dot(c,vec3(.299,.587,.114));ni=mix(vec3(l),ni,.86);vec3 g=mix(day,ni,nt);'+
      'g=(g-.5)*1.06+.5;g+=bl*bs*(1.+nt*.3);vec2 q=v-.5;q.x*=rs.x/rs.y;float vg=smoothstep(.95,.32,length(q));g*=mix(1.,vg,.55+nt*.25);gl_FragColor=vec4(clamp(g,0.,1.),1.);}');
  }catch(e){console.warn('gfx',e);return false;}
  const buf=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,buf);gl.bufferData(gl.ARRAY_BUFFER,new Float32Array([-1,-1,1,-1,-1,1,1,1]),gl.STATIC_DRAW);gl.enableVertexAttribArray(0);gl.vertexAttribPointer(0,2,gl.FLOAT,false,0,0);
  const tex=()=>{const t=gl.createTexture();gl.bindTexture(gl.TEXTURE_2D,t);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE);return t;};
  GFX.src=tex();GFX.fb=[0,1].map(()=>{const t=tex(),f=gl.createFramebuffer();return {t,f,w:0,h:0};});
  GFX.gl=gl;GFX.cv=c;cv.parentNode.insertBefore(c,cv.nextSibling);GFX.ok=true;return true;}
function gfxSize(fb,w,h){const gl=GFX.gl;if(fb.w===w&&fb.h===h)return;fb.w=w;fb.h=h;gl.bindTexture(gl.TEXTURE_2D,fb.t);gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,w,h,0,gl.RGBA,gl.UNSIGNED_BYTE,null);
  gl.bindFramebuffer(gl.FRAMEBUFFER,fb.f);gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.TEXTURE_2D,fb.t,0);}
function gfxSet(on,quiet){if(on&&!gfxInit()){on=false;if(!quiet)toast(L3('이 기기에서는 고급 그래픽을 쓸 수 없어요','Enhanced graphics are not available on this device','此设备无法使用高级画质'),2400);}
  GFX.on=on;document.documentElement.classList.toggle('gfx',on);if(GFX.cv)GFX.cv.style.display=on?'block':'none';GFX.slow=0;
  const cb=document.getElementById('gfxBox');if(cb)cb.checked=on;}
function gfxRender(dt){if(!GFX.on||!GFX.ok)return;const gl=GFX.gl,W2=cv.width,H2=cv.height;if(!W2||!H2)return;
  if(GFX.cv.width!==W2||GFX.cv.height!==H2){GFX.cv.width=W2;GFX.cv.height=H2;}
  const tn=S&&(S.phase==='night'||S.phase==='dusk')?1:0;GFX.night+=(tn-GFX.night)*Math.min(1,dt*1.5);
  gl.bindTexture(gl.TEXTURE_2D,GFX.src);gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,true);gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,cv);
  const bw=Math.max(1,W2>>2),bh=Math.max(1,H2>>2),[A,B]=GFX.fb;gfxSize(A,bw,bh);gfxSize(B,bw,bh);
  const run=(P,fb,w,h,tx,set)=>{gl.bindFramebuffer(gl.FRAMEBUFFER,fb?fb.f:null);gl.viewport(0,0,w,h);gl.useProgram(P.p);gl.activeTexture(gl.TEXTURE0);gl.bindTexture(gl.TEXTURE_2D,tx);gl.uniform1i(P.u.t,0);if(set)set(P.u);gl.drawArrays(gl.TRIANGLE_STRIP,0,4);};
  run(GFX.bright,A,bw,bh,GFX.src,u=>gl.uniform1f(u.th,.74-.06*GFX.night));
  run(GFX.blur,B,bw,bh,A.t,u=>gl.uniform2f(u.d,1/bw,0));run(GFX.blur,A,bw,bh,B.t,u=>gl.uniform2f(u.d,0,1/bh));
  run(GFX.blur,B,bw,bh,A.t,u=>gl.uniform2f(u.d,2/bw,0));run(GFX.blur,A,bw,bh,B.t,u=>gl.uniform2f(u.d,0,2/bh));
  run(GFX.comp,null,W2,H2,GFX.src,u=>{gl.activeTexture(gl.TEXTURE1);gl.bindTexture(gl.TEXTURE_2D,A.t);gl.uniform1i(u.b,1);gl.uniform1f(u.nt,GFX.night);gl.uniform1f(u.bs,.5);gl.uniform2f(u.rs,W2,H2);gl.activeTexture(gl.TEXTURE0);});
  /* drop back to the plain canvas if this costs too much */
  if(dt>.034)GFX.slow+=dt;else GFX.slow=Math.max(0,GFX.slow-dt*.5);
  if(GFX.slow>3&&!/gfxtest/.test(location.search)){gfxSet(false,true);toast(L3('화면이 느려서 고급 그래픽을 껐어요 (O키로 다시 켤 수 있어요)','Enhanced graphics turned off to keep things smooth (O to turn back on)','画面卡顿，已关闭高级画质（按O重新开启）'),3600);}}
{let lastT=0;const _dr=draw;draw=function(now){_dr(now);const dt=lastT?Math.min(.1,(now-lastT)/1000):.016;lastT=now;try{gfxRender(dt);}catch(e){console.warn('gfx',e);gfxSet(false,true);}};}
window.addEventListener('load',()=>{
  gfxSet(gfxPref(),true);
  const sb=document.getElementById('setBox');if(sb){const l=document.createElement('label');l.className='gfxrow';l.innerHTML='<input type="checkbox" id="gfxBox"> '+L3('고급 그래픽 (빛 번짐·색감·비네트, O키)','Enhanced graphics (glow, colour, vignette — O)','高级画质（光晕、色调、暗角，O键）');sb.appendChild(l);
    const cb=l.querySelector('input');cb.checked=GFX.on;cb.addEventListener('change',()=>{gfxSet(cb.checked);try{localStorage.setItem(GFX_KEY,cb.checked?'on':'off');}catch(_){}});}
  window.addEventListener('keydown',e=>{const tg=e.target;if(tg&&(tg.tagName==='INPUT'||tg.tagName==='TEXTAREA'))return;if((e.key||'').toLowerCase()==='o'&&running){gfxSet(!GFX.on);try{localStorage.setItem(GFX_KEY,GFX.on?'on':'off');}catch(_){}toast(GFX.on?L3('고급 그래픽 켬','Enhanced graphics on','高级画质 开'):L3('고급 그래픽 끔','Enhanced graphics off','高级画质 关'),1200);}});
});
