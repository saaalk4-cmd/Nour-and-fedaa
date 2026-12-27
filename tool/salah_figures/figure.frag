#version 300 es
precision highp float; precision highp int;
uniform vec4 A[COUNT], B[COUNT], M[COUNT];
uniform vec3 colour[8];
uniform vec4 view; uniform vec3 centre, mat3d, head, up, fwd; uniform float R, size;
out vec4 frag;
const float CAPU=.927, CAPF=.375, CAPH=.44;

float cone(vec3 p, vec3 a, vec3 b, float r1, float r2){
  vec3 ba=b-a; float l2=dot(ba,ba);
  if(l2<1e-8) return length(p-a)-r1;
  float rr=r1-r2, a2=l2-rr*rr, il2=1./l2;
  vec3 pa=p-a; float y=dot(pa,ba), z=y-l2; vec3 d=pa*l2-ba*y; float x2=dot(d,d), y2=y*y*l2, z2=z*z*l2;
  float k=sign(rr)*rr*rr*x2;
  if(sign(z)*a2*z2>k) return sqrt(x2+z2)*il2-r2;
  if(sign(y)*a2*y2<k) return sqrt(x2+y2)*il2-r1;
  return (sqrt(x2*a2*il2)+y*rr)*il2-r1;
}
float smin(float a,float b,float k){ if(k<=0.) return min(a,b); float h=max(k-abs(a-b),0.)/k; return min(a,b)-h*h*k*.25; }
float smax(float a,float b,float k){ return -smin(-a,-b,k); }
float box(vec3 p, vec3 b, float r){ vec3 q=abs(p)-b+r; return length(max(q,0.))+min(max(q.x,max(q.y,q.z)),0.)-r; }

// nearest thing and what it is made of
vec2 scene(vec3 p){
  float best=1e9, m=0.;
  // clothes, hands, feet: parts of one group melt into each other
  float g[4]; g[0]=g[1]=g[2]=g[3]=1e9; float gm[4]; gm[0]=gm[1]=gm[2]=gm[3]=0.;
  for(int i=0;i<COUNT;i++){
    float d=cone(p,A[i].xyz,B[i].xyz,A[i].w,B[i].w);
    // a hem: cut straight at its end
    if(M[i].x>.5) d=smax(d,dot(p-B[i].xyz,normalize(B[i].xyz-A[i].xyz)),.018);
    int k=int(M[i].z+.5);
    g[k]=smin(g[k],d,M[i].w); gm[k]=M[i].y;
  }
  for(int k=0;k<4;k++) if(g[k]<best){ best=g[k]; m=gm[k]; }
  // the head: skin, hair behind, a white cap on the crown, no face
  vec3 q=p-head; vec3 side=cross(up,fwd);
  float hu=dot(q,up), hf=dot(q,fwd), hs=dot(q,side);
  float skin=length(vec3(hs*1.03,hu*.98,hf*1.0))-R;
  skin=smin(skin,length(vec3(hs,hu+R*.12,hf-R*.99))-R*.13,R*.16);           // nose
  float ear=length(vec3((abs(hs)-R*.99)*1.5,hu+R*.08,hf+R*.02))-R*.2;
  skin=smin(skin,ear,R*.08);
  // behind the ears down to the nape, and a band above them up to the temples
  float hair=length(vec3(hs*1.03,hu*.98,hf+R*.03))-R*1.05;
  float hc=hu*CAPU-hf*CAPF;
  hair=smax(hair,R*.10-(hu*.43-hf*.903),R*.05);
  hair=smax(hair,hc-R*.62,.0);
  // the cap sits back, so the forehead is bare
  float cap=length(vec3(hs*1.02,hu*.97,hf+R*.02))-R*1.12;
  cap=smax(cap,CAPH*R-hc,R*.08);
  cap=smax(cap,hc-R*1.10,R*.20);
  if(skin<best){best=skin;m=1.;}
  if(hair<best){best=hair;m=4.;}
  if(cap<best){best=cap;m=5.;}
  // the mat
  if(mat3d.x>0.){
    float t=.014;
    float d=box(p-vec3(mat3d.z,-t,0.),vec3(mat3d.x,t,mat3d.y),.012);
    if(d<best){best=d;m=6.;}
  }
  return vec2(best,m);
}
vec3 normal(vec3 p){ vec2 e=vec2(.0009,-.0009); return normalize(e.xyy*scene(p+e.xyy).x+e.yyx*scene(p+e.yyx).x+e.yxy*scene(p+e.yxy).x+e.xxx*scene(p+e.xxx).x); }

float line(float d,float a,float b){ return smoothstep(a-.002,a+.002,d)*(1.-smoothstep(b-.002,b+.002,d)); }
vec3 matColour(vec3 p){
  vec2 q=vec2(p.x-mat3d.z,p.z); vec2 h=mat3d.xy;
  vec3 c=colour[6];
  vec2 e=h-abs(q); float edge=min(e.x,e.y);
  c=mix(c,colour[7],line(edge,.028,.046));
  // the arch at the front of a prayer mat (the front is to the left)
  vec2 a=vec2(q.x+h.x-.24,q.y)/vec2(.165,h.y-.075);
  float r=a.x>0.?abs(a.y):length(a); float w=a.x>.9?1.:0.;
  c=mix(c,colour[7],line(r,.90,1.)*(1.-w));
  return c;
}
void main(){
  vec2 uv=(gl_FragCoord.xy/size*2.-1.)/view.z;
  float cy=cos(view.x), sy=sin(view.x), cp=cos(view.y), sp=sin(view.y);
  vec3 dir=-vec3(sy*cp,sp,cy*cp);                 // looking from the side, a little from above
  vec3 right=vec3(cy,0.,-sy), top=cross(right,dir); top=-cross(dir,right);
  vec3 o=centre+right*uv.x+top*uv.y-dir*3.;
  float t=1.; vec2 h; bool hit=false;
  for(int i=0;i<160;i++){ h=scene(o+dir*t); if(h.x<.0006){hit=true;break;} t+=h.x*.85; if(t>6.) break; }
  if(!hit){ frag=vec4(0.); return; }
  vec3 p=o+dir*t, n=normal(p);
  int mi=int(h.y+.5);
  vec3 base = mi==6 ? matColour(p) : colour[mi];
  if(mi==5){ vec3 q=p-head; float hc=dot(q,up)*CAPU-dot(q,fwd)*CAPF; base=mix(colour[7],base,smoothstep(.60*R,.64*R,hc)); }
  vec3 L=normalize(right*-.55+top*.95-dir*.75);
  float nl=dot(n,L);
  float lit=smoothstep(-.75,.95,nl);
  // shadow of the figure on itself and on the mat, soft
  float sh=1.,tt=.02; for(int i=0;i<26;i++){ float d=scene(p+n*.004+L*tt).x; sh=min(sh,.5+.5*d/(.16*tt)); if(sh<0.) break; tt+=clamp(d,.01,.06); if(tt>1.2) break; }
  sh=max(sh,0.); sh=sh*sh*(3.-2.*sh);
  float ao=0.,w=1.; for(int i=1;i<=5;i++){ float d=.022*float(i); ao+=w*(d-scene(p+n*d).x); w*=.72; } ao=clamp(1.-3.2*ao,0.,1.);
  vec3 dark=base*vec3(.70,.60,.78);
  vec3 c=mix(dark,base*1.05,lit*mix(.62,1.,sh));
  c*=mix(.70,1.,ao);
  float rim=pow(1.-max(dot(n,-dir),0.),3.);
  c=mix(c,vec3(1.),.16*rim*step(.0,nl));
  vec3 H=normalize(L-dir); c+=.10*pow(max(dot(n,H),0.),28.)*sh*(mi==6?0.:1.);
  frag=vec4(clamp(c,0.,1.),1.);
}
