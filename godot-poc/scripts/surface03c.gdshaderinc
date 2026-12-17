uniform sampler2D field : repeat_enable, filter_nearest;
uniform bool woodland=false;

// Integer world coordinates keep relief continuous across chunk edges.
vec3 relief(vec2 p){return texture(field,(floor(p)+.5)/512.).rgb;}
vec3 terrain_sample(vec2 p){
 vec3 n=relief(p);
 float broad=relief(p.yx*vec2(.47,-.51)+83.).r;
 // Stagger the turf impressions on an independent, longer period.
 vec2 bend=floor(vec2(broad,relief(p*.29).r)*7.);
 float blades=relief(p+bend).b;
 return vec3(n.r*.58+broad*.42,n.g,.5+(blades-.5)*smoothstep(.26,.58,broad));
}
vec3 sward(vec2 p,vec3 n){
 float bank=smoothstep(.31,.70,n.r);
 float speck=n.g-.5;
 vec3 sod=texture(tile0,(p+.5)/128.).rgb;
 vec3 dry=texture(tile3,(p.yx+49.)/128.).rgb;
 vec3 olive=mix(vec3(.153,.175,.087),vec3(.326,.321,.146),bank);
 vec3 grass=mix(olive,mix(sod,dry,.22+bank*.2),.39)+speck*.083;
 float stem=(n.b-.5)*smoothstep(.26,.58,n.r);
 if(woodland){
  vec3 duff=mix(vec3(.157,.133,.079),vec3(.252,.191,.105),n.g);
  grass=mix(grass*.93,duff,smoothstep(.52,.76,n.r+speck*.17)*.84);
  grass+=vec3(.36,.245,.094)*stem;
 }else{grass+=vec3(.245,.257,.092)*stem;}
 return grass;
}
vec3 loam(vec2 p,vec3 n){
 vec3 dirt=texture(tile1,(p+.5)/128.).rgb;
 return mix(dirt,vec3(.384,.286,.181),.43)+(n.r-.5)*.093+(n.g-.5)*.12;
}
vec3 stonework(vec2 p,vec3 n,float town){
 // A few pixels of bed displacement preserve courses and break up repeating joints.
 vec2 q=p+floor(vec2(n.r-.5,relief(p+68.).r-.5)*vec2(9.,5.));
 vec3 sets=texture(tile2,(q+.5)/128.).rgb;
 vec2 cell=q/mix(vec2(18.,10.),vec2(24.,12.),town);
 cell.x+=mod(floor(cell.y),2.)*.5;
 float choice=relief(floor(cell)*17.).g;
 vec2 f=fract(cell);
 float corner=length(max(abs(f-.5)-vec2(.37,.29),vec2(0.)));
 float join=smoothstep(.15,.21,corner+(n.g-.5)*.10);
 float bevel=(1.-step(.145,f.y))*.047-step(.81,f.y)*.046-step(.928,f.x)*.043;
 vec3 block=vec3(.412,.374,.319)+(choice-.5)*.16+bevel+(n.g-.5)*.13-join*.094;
 float repair=smoothstep(.49,.68,n.r);
 return mix(sets*.82+vec3(.064,.06,.049),block,mix(.12+.28*repair,.57+.32*repair,town));
}
