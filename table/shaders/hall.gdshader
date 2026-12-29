shader_type canvas_item;
render_mode unshaded, blend_disabled;
// The hall behind the lobby: an island with a castle floats in the window. Grain, trees and banners move in the wind,
// the river runs and falls, candles flicker, birds circle. p is a place on the screen in points, 440 wide, the middle of a wider one.
// mask: red moves in the wind, green is water, blue is how far the water has come, alpha is the island itself.
uniform sampler2D hall_picture : filter_linear, repeat_disable;
uniform sampler2D island : filter_linear, repeat_disable;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 size = vec2(440.0, 956.0);
uniform float lift = 0.0; // how far the island hangs above its place on a tall screen
uniform float t = 0.0; // seconds
uniform vec2 foot = vec2(576.0, 900.0);
uniform vec3 spray = vec3(0.55, 0.75, 0.95);
uniform vec2 lamp = vec2(413.0, 462.0);

float h1(float n){return fract(sin(n*127.1)*43758.5453);}
float h2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h2(i),h2(i+vec2(1.,0.)),f.x),mix(h2(i+vec2(0.,1.)),h2(i+vec2(1.,1.)),f.x),f.y);}
float seg(vec2 p,vec2 a,vec2 b){vec2 u=p-a,v=b-a;return length(u-v*clamp(dot(u,v)/dot(v,v),0.,1.));}
vec2 iuv(vec2 q){return (q-vec2(140.,215.))/vec2(552.,745.);}
float candle(vec2 q,vec2 c,float k){float d=length((q-c)*vec2(1.,.9));return exp(-d*d/5200.)*(.12+.10*noise(vec2(t*5.,k)));}
vec2 flame(vec2 q,vec2 c,float k){vec2 u=q-c;float w=exp(-dot(u*vec2(1.,.6),u*vec2(1.,.6))/500.)*smoothstep(16.,-22.,u.y);return vec2((noise(vec2(t*4.,k))-.5)*13.*w,(noise(vec2(t*5.,k+9.))-.5)*7.*w);}
vec3 hall(vec2 p){
	vec2 q=vec2(p.x,p.y-62.)/.52885; if(q.y<0.)q.y=-q.y;
	float side=step(416.,q.x), bx=mix(q.x,832.-q.x,side);
	float w=smoothstep(4.,20.,bx)*(1.-smoothstep(92.,112.,bx))*smoothstep(190.,330.,q.y)*(1.-smoothstep(756.,800.,q.y));
	float ph=t*1.15-q.y*.011+side*1.7;
	vec2 s=q; s.x+=w*(q.y-190.)/570.*8.*sin(ph);
	s+=flame(q,vec2(31.,842.),1.)+flame(q,vec2(798.,842.),2.)+flame(q,vec2(182.,910.),3.)+flame(q,vec2(644.,910.),4.)+flame(q,vec2(694.,1735.),5.);
	vec3 c=texture(hall_picture,s/vec2(832.,1808.)).rgb;
	c*=1.+w*.16*cos(ph);
	float lum=dot(c,vec3(.33)), inwin=smoothstep(262.,268.,q.x)*(1.-smoothstep(546.,552.,q.x))*(1.-smoothstep(960.,980.,q.y))*step(74.,length(q-vec2(408.,203.)));
	c*=1.+inwin*smoothstep(.5,.75,lum)*.8*sin(t*2.2+6.28*h2(floor(q/16.)));
	float m=length(q-vec2(408.,203.)); c+=vec3(.16,.2,.3)*exp(-max(m-60.,0.)/60.)*(.35+.2*sin(t*.6));
	c+=vec3(1.,.62,.25)*(candle(q,vec2(31.,850.),1.)+candle(q,vec2(798.,850.),2.)+.6*candle(q,vec2(182.,915.),3.)+.6*candle(q,vec2(644.,915.),4.)+candle(q,vec2(694.,1740.),5.));
	return c;
}
vec4 birds(vec2 p){
	if(p.y<186.||p.y>420.)return vec4(0.);
	vec4 o=vec4(0.);
	for(int i=0;i<7;i++){float k=float(i),a=t*(.23+.05*h1(k+3.))+k*.62+step(4.,k)*2.4;
		vec2 c=vec2(222.+(135.+34.*h1(k))*cos(a),262.+32.*h1(k+7.)+24.*sin(a)+7.*sin(t*.8+k*2.));
		float far=.5+.5*sin(a), s=mix(.62,1.05,far), dir=-sign(sin(a));
		vec2 u=(p-c)/s; if(dot(u,u)>210.)continue;
		float gl=smoothstep(-.2,.5,sin(t*.7+k*1.9)), f=sin(t*8.5+k*2.)*gl+.35*(1.-gl);
		vec2 b=vec2(dir*1.2,0.), l1=vec2(-4.6,-3.8*f), l2=vec2(-10.,-5.2*f+2.4), r1=vec2(4.6,-3.8*f), r2=vec2(10.,-5.2*f+2.4);
		float d=min(min(seg(u,vec2(0.),l1)-.95,seg(u,l1,l2)-.5),min(seg(u,vec2(0.),r1)-.95,seg(u,r1,r2)-.5));
		d=min(d,length((u-b)*vec2(.62,1.))-1.35);
		float e=1.-smoothstep(-.25,.6,d); vec3 col=mix(vec3(.62,.70,.84),vec3(1.,.97,.9),far);
		if(e>.3) return vec4(col*(sin(a)<0.?-1.:1.),e); }
	return vec4(0.);
}
void fragment(){
	vec2 at=UV*size;
	float wide=max(size.x/440.,1.); // on a tablet the hall grows, the island stays as it is in the middle
	vec2 p=vec2(at.x-(size.x-440.)*.5,at.y);
	vec3 c=hall(vec2(220.,270.)+(p-vec2(220.,270.))/wide);
	vec4 b=birds(p-vec2(0.,lift)); bool back=b.r<0.; vec3 bc=abs(b.rgb);
	if(b.a>0.&&back)c=mix(c,bc,b.a);
	float bob=3.4*sin(t*.75);
	vec2 q=(p-vec2(220.,320.+lift+bob))/.35+vec2(416.,565.);
	if(q.x>141.&&q.x<691.&&q.y>216.&&q.y<958.){
		vec3 m=texture(mask,iuv(q)).rgb;
		float gust=.55+.45*sin(t*.5+q.x*.006);
		vec2 s=q; s.x-=m.r*gust*(5.2*sin(t*1.5-q.x*.02+q.y*.012)+1.8*sin(t*3.3+q.x*.08)+1.5);
		float a=texture(mask, iuv(s)).a;
		vec3 i=texture(island,iuv(s)).rgb;
		float gold=m.r*smoothstep(.15,.4,i.r-i.b);
		i*=1.+gold*.22*sin(q.x*.028-q.y*.01-t*1.7);
		if(m.g>.02){
		  float e=7.; vec2 g=vec2(texture(mask,iuv(q+vec2(e,0.))).b-texture(mask,iuv(q-vec2(e,0.))).b,texture(mask,iuv(q+vec2(0.,e))).b-texture(mask,iuv(q-vec2(0.,e))).b);
		  float fall=smoothstep(610.,650.,q.y); vec2 d=mix(normalize(g+vec2(1e-4)),vec2(0.,1.),fall);
		  float L=mix(22.,58.,fall), r=mix(.8,1.7,fall), f1=fract(t*r), f2=fract(t*r+.5);
		  vec2 q1=q-d*L*(f1-.5), q2=q-d*L*(f2-.5);
		  vec3 w1=mix(i,texture(island,iuv(q1)).rgb,step(.6,texture(mask,iuv(q1)).g)), w2=mix(i,texture(island,iuv(q2)).rgb,step(.6,texture(mask,iuv(q2)).g));
		  vec3 w=mix(w1,w2,abs(2.*f1-1.));
		  float way=m.b*469.;
		  float st=noise(vec2(q.x*mix(.12,.3,fall)+q.y*.05*(1.-fall),way*mix(.10,.035,fall)-t*mix(3.2,5.5,fall)));
		  float st2=noise(vec2(q.x*.55+7.,way*.06-t*8.));
		  w+=vec3(.75,.92,1.)*(smoothstep(.6,.95,st)*.42+smoothstep(.72,1.,st2)*.3*fall);
		  i=mix(i,w,m.g);
		  a*=1.-.75*smoothstep(860.,915.,q.y);
		}
		i+=vec3(1.,.55,.15)*exp(-dot(q-lamp,q-lamp)/160.)*(.55+.25*noise(vec2(t*3.,2.)));
		c=mix(c,i,a);
	}
	vec2 u=q-foot; float mist=exp(-dot(u*vec2(.55,1.),u*vec2(.55,1.))/520.);
	c+=spray*mist*(.35+.5*noise(u*.06+vec2(t*.5,t*1.3)));
	if(dot(u,u)<9000.)for(int k=0;k<18;k++){float n=float(k),f=fract(t*(.6+.4*h1(n))+h1(n+4.));
		vec2 o=vec2((h1(n+floor(t*.6)*0.)-.5)*120.*f,-46.*h1(n+8.)*sin(3.1416*f)+34.*f*f);
		c+=mix(spray,vec3(1.),.4)*(1.-f)*smoothstep(3.2,1.,length(u-o));}
	if(b.a>0.&&!back)c=mix(c,bc,b.a);
	for(int k=0;k<16;k++){float n=float(k),f=fract(t*(.018+.022*h1(n))+h1(n+2.));
		vec2 o=vec2(220.+440.*wide*(h1(n+5.)-.5)+16.*sin(t*.4+n*3.),760.-600.*f); if(abs(p.y-o.y)>90.)continue; float d=length(p-o),z=.7+1.1*h1(n+11.);
		c+=vec3(1.,.8,.38)*(exp(-d*d/(z*z))+.28*exp(-d*d/(26.*z)))*sin(3.1416*f)*(.6+.4*sin(t*2.+n*5.));}
	c=mix(c,vec3(.035,.06,.10),.80*(1.-smoothstep(20.,205.,p.y)));
	c=mix(c,vec3(.025,.075,.06),.86*smoothstep(520.,800.,p.y+956.-size.y));
	COLOR=vec4(c,1.);
}
