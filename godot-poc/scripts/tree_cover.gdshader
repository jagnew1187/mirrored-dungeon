shader_type canvas_item;

// The sprite's vertex alpha carries the animated leaf opacity.
// A shared linear data map restores structural coverage, never RGB.
uniform sampler2D structure : filter_nearest, repeat_disable;

uniform sampler2D hero_atlas : filter_nearest, repeat_disable;
uniform vec2 frame_origin;
uniform vec2 hero_top;
uniform float overlap = 1.0;
varying vec2 hero_pixel;

void vertex() {
 hero_pixel = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy - hero_top;
}

void fragment() {
 float alpha = texture(TEXTURE, UV).a;
 float retained = texture(structure, UV).r;
 float transmission = (alpha - COLOR.a) / 0.62;
 COLOR.a = mix(COLOR.a, alpha, retained);
 // Limit accumulation strictly inside the visible animated character, leaving
 // all the space between limbs and around the outline at full material weight.
 if (all(greaterThanEqual(hero_pixel,vec2(0.0))) && all(lessThan(hero_pixel,vec2(160.0,128.0)))) {
  float body = texture(hero_atlas,(floor(hero_pixel)+frame_origin+0.5)/vec2(textureSize(hero_atlas,0))).a;
  float limit = (0.38 + 0.20*retained) / overlap;
  COLOR.a = mix(COLOR.a, alpha-transmission*(1.0-limit),body);
 }
}
