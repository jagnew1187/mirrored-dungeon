shader_type canvas_item;
uniform sampler2D tile0 : repeat_enable, filter_nearest;
uniform sampler2D tile1 : repeat_enable, filter_nearest;
uniform sampler2D tile2 : repeat_enable, filter_nearest;
uniform sampler2D tile3 : repeat_enable, filter_nearest;
uniform vec2 map_size;
uniform int floor_variant;
uniform vec4 streets[24];
uniform float widths[24];
uniform vec4 plaza;
float block(vec2 p,vec4 b){
 vec2 edge=max(b.xy-p,p-b.zw);
 return max(edge.x,edge.y);
}
#include "res://scripts/surface03c.gdshaderinc"
void fragment(){
 vec2 p=floor(UV*map_size);
 float square=block(p,plaza);
 float edge=square;
 for(int i=0;i<24;i++){if(widths[i]<0.){break;}edge=min(edge,block(p,streets[i])-widths[i]);}
 vec3 n=terrain_sample(p);
 float grit=n.g-.5;
 float fault=(n.r-.5)*24.+grit*11.;
 float rim=edge+fault*.43;
 vec3 grass=sward(p,n)*.94;
 vec3 earth=loam(p,n)*vec3(.91,.93,.96);
 float margin=smoothstep(16.,88.,edge+fault*2.3);
 vec3 yard=mix(earth,grass,margin);
 float market=1.-smoothstep(-10.,14.,square+fault);
 float cart=1.-smoothstep(90.,111.,abs(p.y-1250.));
 vec3 road=stonework(p,n,.38+.62*max(cart,market));
 float wear=smoothstep(.48,.76,n.r+grit*.15);
 road=mix(road,earth,.06+.34*wear+.26*smoothstep(-22.,3.,rim));
 road*=vec3(.94,.947,.947)+.045*market;
 float curb=1.-smoothstep(3.,6.,abs(edge+4.+grit*3.));
 road+=curb*(.046-.12*step(-2.,edge))*(1.-wear);
 COLOR=vec4(mix(road,yard,smoothstep(-4.,13.,rim)),1.);
}
