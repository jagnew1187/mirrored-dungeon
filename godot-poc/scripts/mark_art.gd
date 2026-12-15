extends RefCounted
# Hand-pixelled silhouettes. Shared by HUD, purse and item inspection.
static var cache: Dictionary={}
const CROWN=[
 ".....oooooo.....","...oohhhhhhoo...","..ohyyyyyyyygo..",
 ".ohygddddddgygo.",".oygdyddddydygo.","ohydyyyydyyydygo",
 "ohydyyyyyyyydygo","ohydyyyyyyyydygo","oyyddyyyyyyddygo",
 "oyyddddddddddygo","oyyddhhhhhhddygo",".oygddddddddggo.",
 ".oggyyyyyyyyggo.","..oggggggggggo..","...oobbbbbboo...",".....oooooo....."]
const GRAIN=[
 "................","................","......oooo......",
 "....oohhhhoo....","...ohyyyyyygo...","...oygdyygdgo...",
 "..ohydgdydgygo..","..ohydydygdygo..","..oyyddgyddygo..",
 "..oyydydygdygo..","...ogddyydggo...","...ogyyyygggo...",
 "....ooggggoo....","......oooo......","................","................"]
const FALSE_GRAIN=[
 "................","................",".......ooo......",
 ".....ohyhhoo....","...ohyygyyygo...","...oygdyygdgo...",
 "..ohydggydgygo..","..ogydyydgdygo..","..oygddyydgygo..",
 "..oyydydygdygo..","...ogddydyggo...","....gyygygggo...",
 "....oobgggoo....","......ooo.......","................","................"]
const BOTTLE=[
 ".....oooooo.....",".....ohyygo.....","....oswwssbo....",
 "....obsssbbo....",".....os..bo.....",".....ow..bo.....",
 "....ow....bo....","...ows.....bo...","..owrrrrrrrrbo..",
 "..oswhrraaaabo..","..oswhraaaadbo..","..obhrraadddbo..",
 "..obbrraadddbo..","...obddddddbo...","....obbbbbbo....",".....oooooo....."]
const BREAD=[
 "................","................","................","................",
 "......ooooo.....","....oohhyhyoo...","...ohyghyghygo..","..ohyggyggygygo.",
 ".ohygghgghgyygo.",".oyyyyyyyyyyggo.",".ogggggggggggo..",
 "..oobbbbbbboo...","....ooooooo.....","................","................","................"]
static func icon(id: String) -> Texture2D:
 if cache.has(id): return cache[id]
 var rows: Array=CROWN if id=="kingdom" else (GRAIN if id=="people" else (BREAD if id=="loaf" else BOTTLE))
 var colors: Dictionary={"o":"16121d","h":"fff4bf","y":"ffcd55","g":"bb792a","b":"534055","w":"f5ffff","s":"91bbcf","r":"ff584c","a":"de2037","d":"87152a"}
 if id=="counterfeit_people_mark":
  rows=FALSE_GRAIN
  colors.merge({"h":"f6e2a3","y":"c6a569","g":"92734d","d":"65543e","b":"527163"},true)
 if id in ["people","kingdom"]: colors.d="834519"
 if id.contains("blue"): colors.merge({"r":"4edfff","a":"247bf3","d":"27259e"},true)
 var image:=Image.create(16,16,false,Image.FORMAT_RGBA8)
 for y in 16:
  for x in 16:
   var c: String=rows[y][x]
   if c!="." and not (id.begins_with("small") and y in [8,9] and c in ["r","a"]): image.set_pixel(x,y,Color(colors[c]))
 cache[id]=ImageTexture.create_from_image(image)
 return cache[id]
