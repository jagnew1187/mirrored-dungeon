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
void fragment(){
 vec2 p=floor(UV*map_size);
 float square=block(p,plaza);
 float edge=square;
 for(int i=0;i<24;i++){if(widths[i]<0.){break;}edge=min(edge,block(p,streets[i])-widths[i]);}
 float grain=texture(tile1,p/192.0).r;
 vec3 grass=mix(texture(tile0,p/128.0).rgb,texture(tile3,p/128.0).rgb,.25);
 vec3 earth=texture(tile1,p/128.0).rgb;
 vec3 base=mix(earth*.86,grass,smoothstep(15.,86.,edge+grain*71.-30.));
 // Compressed depth axis, staggered granite setts and a dressed curb.
 vec2 grid=p/vec2(27.,13.);
 grid.x+=.5*mod(floor(grid.y),2.);
 vec2 joint=fract(grid);
 float light=texture(tile1,(floor(grid)+.5)/64.).r;
 vec3 stone=texture(tile2,(p+vec2(6.*sin(p.y*.021),3.*sin(p.x*.023)))/vec2(190.,119.)).rgb;
 vec3 sett=mix(stone,vec3(.43,.40,.35),.58)*(.64+light);
 sett*=1.+.13*step(joint.y,.17)-.26*step(.9,joint.y)-.18*step(.94,joint.x);
 float arterial=1.-smoothstep(94.,109.,abs(p.y-1250.));
 vec3 road=mix(stone*vec3(.95,.98,1.),sett,.22+.63*arterial);
 road=mix(road,sett*vec3(1.12,1.03,.94),1.-smoothstep(-4.,6.,square));
 road*=.82+.12*smoothstep(-3.,-1.,-edge)+.1*sin(p.y*.019)*sin(p.x*.013);
 float rim=edge+grain*5.-2.;
 if(rim> -11. && rim<2.){
  road=sett*1.09;
  if(rim< -8. || rim>0.)road*=.49;
 }
 COLOR=vec4(mix(road,base,smoothstep(1.,9.,rim)),1.);
}
