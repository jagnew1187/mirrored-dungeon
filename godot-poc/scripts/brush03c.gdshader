shader_type canvas_item;
// Use the original branchwork and alpha. Lift sun-facing clusters, cool the interior.
void fragment(){
 vec3 leaf=COLOR.rgb;
 float green=smoothstep(-.016,.041,leaf.g-leaf.b);
 float sun=clamp(1.12-.53*UV.y-.34*UV.x,.23,1.);
 vec3 shade=leaf*vec3(.76,.86,.78)+vec3(.012,.023,.013);
 vec3 light=leaf*vec3(.93,.94,.83)+vec3(.016,.012,.008);
 COLOR.rgb=mix(leaf,mix(shade,light,sun),green);
}
