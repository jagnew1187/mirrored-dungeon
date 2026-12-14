extends RefCounted
## Coarse road graph over actual map polylines. Fine clearance uses area's AStarGrid2D.
static func v(p: Variant) -> Vector2: return p if p is Vector2 else Vector2(p[0],p[1])
static func route(roads: Array,from: Vector2,to: Vector2) -> PackedVector2Array:
	if from.distance_to(to)<80: return PackedVector2Array([to])
	var graph:=AStar2D.new();var segments: Array=[]
	for line in roads:
		for i in range(1,line.size()):
			var pair: Array=[]
			for point in [v(line[i-1]),v(line[i])]:
				var id: int=graph.get_closest_point(point) if graph.get_point_count()>0 else -1
				if id<0 or graph.get_point_position(id).distance_to(point)>16:
					id=graph.get_point_count();graph.add_point(id,point)
				pair.append(id)
			if pair[0]!=pair[1]: graph.connect_points(pair[0],pair[1]);segments.append(pair)
	if segments.is_empty(): return PackedVector2Array([to])
	var endpoints: Array=[]
	for point in [from,to]:
		var best:=INF;var projection:=Vector2.ZERO;var chosen: Array=[]
		for segment in segments:
			var p:=Geometry2D.get_closest_point_to_segment(point,graph.get_point_position(segment[0]),graph.get_point_position(segment[1]))
			if p.distance_squared_to(point)<best: best=p.distance_squared_to(point);projection=p;chosen=segment
		var id:=graph.get_point_count();graph.add_point(id,projection)
		for edge in chosen: graph.connect_points(id,edge)
		endpoints.append(id)
	var result:=graph.get_point_path(endpoints[0],endpoints[1])
	# Points on the same segment need no trip to an endpoint and back.
	if graph.are_points_connected(endpoints[0],endpoints[1])==false:
		var first:=graph.get_point_connections(endpoints[0]);var last:=graph.get_point_connections(endpoints[1])
		if first.size()==2 and last.size()==2 and first.has(last[0]) and first.has(last[1]): result=PackedVector2Array([graph.get_point_position(endpoints[0]),graph.get_point_position(endpoints[1])])
	if result.is_empty(): return PackedVector2Array() # Disconnected authored roads fall back to fine local navigation.
	result.append(to);return result
