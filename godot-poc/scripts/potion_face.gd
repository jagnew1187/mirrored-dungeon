extends Control
const Art=preload("res://scripts/mark_art.gd")
const ThemeKit=preload("res://scripts/ui_theme.gd")
var icon_id: String
var amount:=0
var tenth:=0
var hotkey: String
func refresh(slot: Dictionary,wait: float,key: String,can: bool) -> void:
 var art: String=slot.id
 if art in ["","tonic"]: art="red" if key=="H" else "blue"
 var time:=ceili(wait*10)
 modulate=Color.WHITE if can and slot.count>0 else Color(.75,.75,.75,.8)
 if [icon_id,amount,tenth,hotkey]==[art,slot.count,time,key]:return
 icon_id=art;amount=slot.count;tenth=time;hotkey=key
 queue_redraw()

func _draw() -> void:
 if icon_id=="":return
 var mid:=floorf(size.x*.5)
 draw_texture_rect(Art.icon(icon_id),Rect2(mid-16,1,32,32),false)
 var value: String=str(amount) if tenth==0 else "%.1fs"%(tenth*.1)
 var font: Font=ThemeKit.BODY_FONT
 draw_string_outline(font,Vector2(0,size.y-5),value,HORIZONTAL_ALIGNMENT_CENTER,size.x,14,4,Color("100f16"))
 draw_string(font,Vector2(0,size.y-5),value,HORIZONTAL_ALIGNMENT_CENTER,size.x,14,Color("ffeab3") if tenth==0 else Color("ffc15e"))
