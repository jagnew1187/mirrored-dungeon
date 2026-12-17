uniform sampler2D sections : filter_nearest, repeat_disable;
vec2 read_section(int row,int channel){
 vec3 val=round(texelFetch(sections,ivec2(row,channel),0).rgb*255.);
 return vec2(val.r+256.*val.g,val.b);
}
vec3 streambed(vec2 p,vec3 n,vec3 land,float tread,float major){
 float row=(p.y-world_offset.y)/24.;
 int k=clamp(int(row),0,43);
 float t=row-float(k);
 float head=read_section(k,0).x;
 float tail=read_section(k+1,0).x;
 vec2 run=mix(read_section(k,1),read_section(k+1,1),t);
 float stream=(p.x-mix(head,tail,t))/length(vec2(1.,(tail-head)/24.));
 bool trunk=!woodland && abs(p.x-run.x)<run.y+50.;
 float channel=trunk?p.x-run.x:stream;
 float wide=trunk?run.y:17.+7.*sin(p.y*.018)+6.*n.r;
 float edge=abs(channel)-wide;
 if(edge>47.)return land;
 float grain=n.g-.5;
 float erode=(n.r-.5)*23.+grain*12.;
 float rim=edge+erode;
 float shallow=trunk?0.:smoothstep(.26,.84,tread);
 float reach=woodland?1.:1.-smoothstep(run.x-64.,run.x,p.x);
 if(trunk){
  reach=1.;
  if(channel<0.)edge=min(edge,abs(stream)-17.);
 }
 float foam=1.-smoothstep(0.,3.,abs(rim+2.));
 float depth=1.-smoothstep(-wide*.72,1.,rim);
 vec3 shore=mix(vec3(.247,.226,.123),vec3(.36,.286,.18),n.r);
 float reed=(n.b-.5)*smoothstep(1.,12.,edge);
 shore+=grain*.16+vec3(.32,.35,.105)*reed;
 shore=mix(shore,land,smoothstep(2.,34.,rim));
 vec3 bank=mix(shore,vec3(.115,.115,.071),.53*(1.-smoothstep(0.,6.,abs(rim-1.))));
 float shift=floor(TIME*4.);
 vec3 ripple=relief(vec2(floor(p.x*.24),p.y-shift));
 vec3 wave=relief(vec2(p.x*.33+45.,floor(p.y*.73)-floor(TIME*2.)));
 float glint=step(.74,ripple.g)*step(.46,wave.r);
 vec3 pool=mix(vec3(.245,.306,.251),vec3(.088,.179,.172),depth*(trunk?1.:.72));
 pool+=grain*.047+(ripple.g-.5)*.057+glint*.091+foam*.049;
 pool*=1.-.24*(1.-smoothstep(-10.,0.,channel+wide+erode));
 vec3 rock=texture(tile2,(p+.5)/128.).rgb;
 pool=mix(pool,rock*.87,(1.-depth)*.35);
 // The ford follows the actual worn surface. Gravel crowns project above water.
 float cobble=smoothstep(.36,.45,rock.r+grain*.13);
 vec3 ford=mix(pool,rock*vec3(1.04,1.,.96),.21+.72*cobble);
 pool=mix(pool,ford,shallow);
 vec3 result=mix(pool,bank,smoothstep(-2.,1.,rim));
 if(!trunk)result=mix(result,land,shallow*smoothstep(-4.,14.,edge));
 return mix(land,result,reach);
}
// Offset courses compressed along the depth axis. Chipped edges catch northern light.
vec3 ashlar(vec2 p,vec2 size,vec3 n){
 vec2 uv=p/size;
 uv.x+=.5*mod(floor(uv.y),2.);
 float stone=relief(floor(uv)*vec2(19.,13.)).g;
 vec2 joint=fract(uv)*size+(n.g-.5)*1.18;
 float cut=min(min(joint.x,size.x-joint.x),min(joint.y,size.y-joint.y));
 vec3 wall=mix(vec3(.28,.243,.193),vec3(.51,.46,.373),stone)+(n.g-.5)*.17;
 wall+=.095*(1.-step(2.,min(joint.x,joint.y)));
 wall*=mix(.57,1.,step(.73,cut));
 wall*=mix(.82,1.,step(1.85,size.y-joint.y));
 return wall;
}
vec3 causeway(vec2 p,vec3 land,vec3 n,vec3 paving){
 vec2 q=p-vec2(8740.,1760.);
 float x=abs(q.x);
 float y=abs(q.y);
 if(x>183.||q.y< -115.||q.y>166.)return land;
 // Cast shadow across the current and under both stone springers.
 if(q.y>74.&&q.y<154.&&x<136.)land*=.56+.44*smoothstep(120.,154.,q.y);
 if(x<158.&&q.y>=-92.&&q.y<=78.){
  vec3 deck=mix(paving,ashlar(q+vec2(0,3),vec2(22,11),n),.34);
  deck*=.95-.22*(1.-smoothstep(-77.,-50.,q.y))-.095*(1.-smoothstep(0.,8.,abs(y-35.)));
  deck*=1.-.24*smoothstep(59.,79.,y);
  land=mix(land,deck,1.-smoothstep(119.,156.,x));
 }
 if(q.y>=78.&&q.y<136.&&x<126.){
  // Twin arches and a cutwater. The water remains animated inside each opening.
  vec2 local=vec2((x-55.)/41.,(q.y-137.)/35.);
  float arch=length(local);
  vec3 wall=ashlar(q,vec2(20.,10.),n);
  if(arch>1.){
   if(arch<1.27){
    float angle=atan(local.y,local.x);
    wall=vec3(.45,.399,.312)+(n.g-.5)*.165;
    wall*=.68+.32*step(.096,fract(angle*4.1));
   }
   land=wall*(.83-.31*smoothstep(112.,137.,q.y))+.026*step(1.23,arch);
  }else{land*=.38+.62*smoothstep(100.,138.,q.y);}
  if(x<11.&&q.y>110.)land=ashlar(q,vec2(14.,8.),n)*.89;
 }
 float rail=q.y<0.?q.y+99.:q.y-63.;
 if(x<143.&&rail>=0.&&rail<26.){
  land=ashlar(q+vec2(5.,3.),vec2(19.,8.),n)*.76;
  if(rail<10.)land=ashlar(vec2(q.x,rail),vec2(29.,10.),n)*1.24;
  if(rail<2.)land+=.102;
  if(rail>=10.&&rail<13.)land*=.58;
  if(n.r>.59&&rail>15.)land*=vec3(.72,.87,.58);
 }
 // Four flared end blocks and two low pier caps.
 float post=min(abs(x-133.),x);
 if(post<=12.&&rail>=-10.&&rail<29.){
  land=ashlar(vec2(q.x,rail),vec2(18.,9.),n)*.84;
  if(rail<5.)land=ashlar(vec2(q.x+14.,rail+10.),vec2(28.,16.),n)*1.3;
  if(post>10.||rail>26.)land*=.61;
  if(rail< -8.)land+=.11;
 }
 return land;
}
