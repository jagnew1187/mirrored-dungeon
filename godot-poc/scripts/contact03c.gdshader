shader_type canvas_item;
uniform sampler2D field : repeat_enable, filter_nearest;
uniform int family;
varying vec2 location;
void vertex(){location=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;}
void fragment(){
 vec2 p=floor(location);
 vec3 n=texture(field,(p+.5)/512.).rgb;
 vec2 q=UV*2.-1.;
 float tuft=n.b-.5;
 float wear=family==5 ? max(abs(q.x),abs(q.y)) : length(q);
 float grit=n.g-.5;
 float patch=(n.r-.5)*.56+grit*.32;
 float soil=(1.-smoothstep(.30,.94,wear+patch))*(1.-smoothstep(.84,1.,wear));
 float shade=length((q-vec2(.13,.10))*vec2(1.15,1.8));
 float core=1.-smoothstep(.08,.84,shade+patch*.48);
 if(family==5){core=1.-smoothstep(.36,.97,max(abs(q.x)*1.04,abs(q.y)*3.)+patch*.31);}
 vec3 hue=family==1 ? vec3(.31,.212,.125) : vec3(.34,.255,.155);
 if(family==4){hue=vec3(.19,.19,.09);}
 vec3 tint=mix(hue+grit*.13+tuft*.29,vec3(.065,.049,.028),core);
 float strength=family==5?.32:.46;
 COLOR=vec4(tint,soil*strength+core*.22);
}
