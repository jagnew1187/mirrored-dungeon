shader_type canvas_item;
uniform sampler2D tile0 : repeat_enable, filter_nearest;
uniform sampler2D tile1 : repeat_enable, filter_nearest;
uniform sampler2D tile2 : repeat_enable, filter_nearest;
uniform sampler2D tile3 : repeat_enable, filter_nearest;
uniform vec2 map_size;
uniform vec2 world_offset;
uniform float world_tint=0.5;
uniform bool camp=false;
// TC-02 surface-only comparison. 0 preserves the original sampling exactly.
uniform int floor_variant=0;
uniform bool comparison_interior=false;
uniform int count=0;
uniform vec4 segments[112];
uniform vec4 grades[28];
float random(vec2 p){return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);}
#include "res://scripts/surface03c.gdshaderinc"
#include "res://scripts/watershed.gdshaderinc"
void fragment(){
 vec2 p=floor((UV*map_size+world_offset));
 float path=10000.0; float branch=10000.0; float paving=10000.0; float highway=10000.0;
 for(int i=0;i<112;i++){if(i>=count){break;}vec2 a=segments[i].xy;vec2 b=segments[i].zw;vec2 ab=b-a;float t=clamp(dot(p-a,ab)/dot(ab,ab),0.0,1.0);float grade=grades[i/4][i%4];float gap=length(p-(a+t*ab));if(grade<.95){highway=min(highway,gap);}
 else if(grade<2.){branch=min(branch,gap);}
 else{path=min(path,gap);}}
 vec3 n=terrain_sample(p);
 float grit=n.g-.5;
 float rough=(n.r-.5)*43.+grit*16.;
 // Gradual flare at the lip, with a short shared compacted shoulder.
 float flare=1.-smoothstep(40.,127.,highway);
 float apron_path=1.-smoothstep(21.,111.,min(branch,highway*.85));
 float lane=branch*mix(1.63,1.33,flare);
 paving=min(highway*.88,lane);
 float foot=path*mix(3.92,3.13,apron_path);
 float tread=1.-smoothstep(36.,100.,paving+rough);
 float narrow=1.-smoothstep(23.,95.,foot+rough*1.24);
 narrow*=mix(.76-.45*smoothstep(.42,.75,n.r+grit*.28),.92,apron_path);
 tread=max(tread,narrow);
 float track=1.-smoothstep(5.,22.,abs(highway+rough*.14-36.));
 if(camp){
  // Overlapping walks between the tents, watch fire, stores and roster.
  float apron=length((p-vec2(514.,406.))/vec2(357.,194.));
  apron=min(apron,length((p-vec2(785.,359.))/vec2(228.,153.)));
  apron=min(apron,length((p-vec2(279.,357.))/vec2(169.,156.)));
  apron=min(apron,length((p-vec2(322.,526.))/vec2(171.,135.)));
  tread=max(tread,1.-smoothstep(.68,1.22,apron+rough*.011));
 }
 vec3 grass=sward(p,n);
 vec3 earth=loam(p,n);
 float fringe=4.*tread*(1.-tread);
 vec3 ground=mix(grass,earth,tread);
 ground+=fringe*(n.b-.5)*vec3(.13,.14,.05);
 float primary=1.-smoothstep(46.,78.,highway+rough*.66);
 float minor=1.-smoothstep(4.,53.,paving+rough);
 float broken=smoothstep(.34,.66,n.r+grit*.13);
 float civil=woodland?0.:smoothstep(4040.,8650.,p.x);
 float stone=max(primary*(.55+.41*civil-.29*broken),minor*(.18+.27*broken));
 if(camp){stone*=.21;}
 if(comparison_interior){stone=1.;}
 vec2 sp=floor_variant==0?p:floor(p/(floor_variant==1?1.25:1.5));
 if(floor_variant==3){sp+=floor(vec2(sin(p.y*.019),sin(p.x*.017))*6.);}
 vec3 surface=mix(ground,stonework(sp,n,.0),stone);
 float worn=smoothstep(.35,.58,relief(p*.41).r+grit*.12);
 float wheel=highway-35.+rough*.22;
 float rut=1.-smoothstep(1.,5.,abs(wheel));
 surface*=1.-track*.092-rut*worn*.213;
 surface+=.039*worn*(1.-smoothstep(.8,2.8,abs(wheel+4.)));
 // Offset the minor tracks around the inside of the turning radius.
 // A smooth minimum keeps the highway pair uninterrupted through a fork.
 float side=branch-21.;
 float main=highway-35.;
 float blend=max(0.,1.-abs(side-main)/37.);
 float curve=min(side,main)-9.25*blend*blend;
 float turning=smoothstep(30.,54.,highway)*(1.-smoothstep(42.,65.,branch));
 float groove=abs(curve+rough*.14);
 surface*=1.-turning*(.048*(1.-smoothstep(2.,13.,groove))+.14*worn*(1.-smoothstep(.7,4.,groove)));
 surface=streambed(p,n,surface,tread,highway);
 if(!woodland && abs(p.x-8740.)<184. && abs(p.y-1760.)<170.)surface=causeway(p,surface,n,stonework(p,n,.72));
 surface*=mix(vec3(.90,.937,.907),vec3(.964,.938,.899),world_tint);
 COLOR=vec4(surface,1.);
}
