#version 300 es
precision highp float;
out vec4 o;
uniform vec2 uRes;uniform float uT;uniform vec2 uM;uniform vec3 uI;
float h11(float n){return fract(sin(n*127.1)*43758.5453);}
float h21(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
vec2 h22(vec2 p){float n=h21(p);return vec2(n,h21(p+n+17.7));}
float h31(vec3 p){p=fract(p*0.3183099+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float n3(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);
return mix(mix(mix(h31(i),h31(i+vec3(1,0,0)),f.x),mix(h31(i+vec3(0,1,0)),h31(i+vec3(1,1,0)),f.x),f.y),
mix(mix(h31(i+vec3(0,0,1)),h31(i+vec3(1,0,1)),f.x),mix(h31(i+vec3(0,1,1)),h31(i+vec3(1,1,1)),f.x),f.y),f.z);}
float fbm(vec3 p){float a=.5,s=0.;for(int i=0;i<5;i++){s+=a*n3(p);p=p*2.03+vec3(1.7,9.2,3.1);a*=.5;}return s;}
vec3 nebula(vec2 uv,float z,float t,float heat){
 vec3 p=vec3(uv*z,t*0.03);
 vec2 q=vec2(fbm(p),fbm(p+vec3(5.2,1.3,2.8)));
 float f=fbm(p+3.0*vec3(q,0.));
 float dens=smoothstep(0.36,0.88,f);
 vec3 cold=mix(vec3(0.04,0.07,0.38),vec3(0.0,0.55,0.75),q.x);
 vec3 warm=mix(vec3(0.8,0.1,0.45),vec3(1.0,0.5,0.15),q.y);
 vec3 col=mix(cold,warm,smoothstep(0.35,0.75,q.y+heat*0.35));
 col*=dens*dens*1.8+0.025*f;
 col+=pow(max(f-0.62,0.),2.)*vec3(1.0,0.85,0.65)*9.*dens;
 col*=1.-0.5*smoothstep(0.5,0.75,q.x)*(1.-dens);
 col*=1.+heat*0.7;
 return col;
}
vec3 starTemp(float k){return mix(mix(vec3(1.,.55,.3),vec3(1.,.95,.85),smoothstep(0.,.5,k)),vec3(.6,.75,1.),smoothstep(.5,1.,k));}
vec3 stars(vec2 uv,float scale,float t,float seed){
 vec2 g=uv*scale;vec2 id=floor(g);vec2 f=fract(g)-.5;
 vec3 acc=vec3(0);
 for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){
  vec2 o2=vec2(float(x),float(y));vec2 cid=id+o2;vec2 r=h22(cid+seed);
  float present=step(0.8,h21(cid*1.37+seed));
  vec2 pos=o2+(r-.5)*.7-f;
  float d2=dot(pos,pos);
  float mag=pow(h21(cid+seed*3.1),3.);
  float tw=.75+.25*sin(t*(1.+r.x*3.)+r.y*40.);
  float b=(0.35+mag*1.8)*tw;
  float glow=exp(-d2*130.)+0.12*exp(-d2*14.);
  float spike=(exp(-abs(pos.x)*14.)*exp(-pos.y*pos.y*1500.)+exp(-abs(pos.y)*14.)*exp(-pos.x*pos.x*1500.))*step(0.45,mag)*0.6;
  acc+=present*b*(glow+spike)*starTemp(h21(cid+7.7));
 }
 return acc;
}
vec3 shoot(vec2 uv,float t){
 float per=6.5;float id=floor(t/per);float ph=fract(t/per)*per;float dur=0.9;
 if(ph>dur)return vec3(0);
 vec2 st=(vec2(h11(id+1.),h11(id+2.))-.5)*vec2(1.2,.7);
 vec2 dir=normalize(vec2(1.,-.5-.4*h11(id+4.)));
 if(h11(id+5.)>.5)dir.x=-dir.x;
 float k=ph/dur;
 vec2 head=st+dir*k*0.9;
 vec2 tail=head-dir*0.3*sin(k*3.1416);
 vec2 pa=uv-tail,ba=head-tail;
 float hh=clamp(dot(pa,ba)/max(dot(ba,ba),1e-5),0.,1.);
 float d=length(pa-ba*hh);
 return vec3(.9,.95,1.)*exp(-d*d*9000.)*sin(k*3.1416)*(0.2+hh*1.4);
}
void main(){
 vec2 uv=(gl_FragCoord.xy-.5*uRes)/uRes.y;
 float heat=0.,ring=0.;
 if(uI.z>0.){
  vec2 dv=uv-uI.xy;float d=length(dv);float age=uT-uI.z;
  ring=exp(-pow((d-age*0.7)*16.,2.))*exp(-age*1.2);
  uv+=normalize(dv+1e-5)*ring*0.06;
  heat=exp(-age*0.7)*exp(-d*1.5);
 }
 vec2 m=uM;
 vec3 col=vec3(0.005,0.006,0.015);
 col+=nebula(uv+m*0.03,1.6,uT,heat)*1.0;
 col+=nebula(uv+m*0.08+vec2(7.,3.),3.2,uT*1.3+20.,heat)*0.3;
 col+=stars(uv+m*0.02,7.,uT,1.)*0.8;
 col+=stars(uv+m*0.05+vec2(3.1,1.7),13.,uT,2.)*0.9;
 col+=stars(uv+m*0.1+vec2(8.3,4.2),22.,uT,3.)*0.6;
 col+=shoot(uv,uT);
 col+=ring*vec3(1.,.6,.3)*0.3;
 col*=1.-0.4*dot(uv,uv);
 col=1.-exp(-col*1.2);
 col=pow(col,vec3(1./2.2));
 o=vec4(col,1.);
}
