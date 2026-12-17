extends Node2D
func _draw() -> void:
	for x in [-39,-12,16,42]:
		draw_rect(Rect2(x-5,-1,13,4),Color("231b17ab"))
		draw_rect(Rect2(x-4,-27,7,28),Color("342314"))
		draw_rect(Rect2(x-3,-27,3,25),Color("886540"))
	for y in [-25,-12]:
		draw_rect(Rect2(-44,y,93,8),Color("392918"))
		draw_rect(Rect2(-44,y,93,4),Color("826340"))
		draw_line(Vector2(-44,y),Vector2(49,y),Color("b09768"),1)
		for x in [-39,-12,16,42]:draw_rect(Rect2(x,y+2,2,2),Color("282420"))
