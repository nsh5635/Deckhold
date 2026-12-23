shader_type spatial;
uniform vec4 roads[16];
uniform int road_count;
uniform vec2 bounds;
uniform bool water;
uniform float seconds;
varying vec2 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
float hash(vec2 x){
	vec3 q=fract(vec3(x.xyx)*.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float noise(vec2 x){
	vec2 i=floor(x),f=fract(x);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
float segment(vec2 x, vec4 ab){
	vec2 s=ab.zw-ab.xy;
	return length(x-ab.xy-s*clamp(dot(x-ab.xy,s)/max(dot(s,s),.001),0.,1.));
}
void fragment(){
	float n=noise(p*.51)*.53+noise(p*1.76)*.27+noise(p*7.6)*.13+noise(p*38.)*.07;
	if(water){
		vec2 q=p*vec2(1.6,9.)+vec2(seconds*.63,sin(p.x*3.+seconds)*.28);
		float wave=noise(q)+.28*noise(q*2.-seconds);
		ALBEDO=mix(vec3(.047,.305,.334),vec3(.184,.612,.548),n);
		EMISSION=vec3(.091,.128,.142)+vec3(.48,.51,.49)*smoothstep(.85,1.13,wave);
		ROUGHNESS=.43;
	}else{
		float d=100.;
		for(int i=0;i<road_count;i++){d=min(d,segment(p,roads[i]));}
		vec2 edge=min(p,bounds-p);
		float fade=smoothstep(-1.,2.,min(edge.x,edge.y));
		vec3 grass=mix(vec3(.228,.348,.143),vec3(.317,.455,.163),n)*(.8+.2*fade);
		vec3 sand=mix(vec3(.395,.313,.208),vec3(.616,.526,.365),n);
		ALBEDO=mix(grass,sand,1.-smoothstep(.83,.99,d+(noise(p*5.)-.5)*.28+(noise(p*21.)-.5)*.14));
		ROUGHNESS=1.;
	}
	float glow=exp(-length((p-vec2(.3,3.))*.16));
	EMISSION+=vec3(.45,.302,.135)*glow+vec3(.023,.044,.061);
	SPECULAR=.1;
}