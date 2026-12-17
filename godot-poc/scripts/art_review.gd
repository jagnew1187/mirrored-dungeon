extends RefCounted
# Resolve lazily when a scene first asks for art.
static var resolved:=false
static var enabled:=false
static var active:bool:
 get:
  if not resolved:
   enabled="--original-art" not in OS.get_cmdline_user_args()
   if OS.has_feature("web"):
    enabled=str(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('review')"))!="0"
   resolved=true
  return enabled

# Independent of the existing prop rollback. The normal build always uses layered trees.
static var tree_mode:int=-1
static func legacy_trees()->bool:
 if tree_mode<0:
  var legacy:bool="--legacy-trees" in OS.get_cmdline_user_args()
  if OS.has_feature("web"):
   legacy=str(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('trees')"))=="legacy"
  tree_mode=int(legacy)
 return tree_mode==1
