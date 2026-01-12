extends MeshInstance3D
class_name SoftBodyBlob

## A procedurally animated soft-body blob with spring physics.
## Features smooth rendering, googly eyes, and configurable physics parameters.

#region Visual Configuration
@export_group("Appearance")
@export var blob_color: Color = Color(0.3, 0.9, 0.3, 0.95)
@export var rim_color: Color = Color(0.7, 1.0, 0.7, 1.0)
@export var radius: float = 0.5
@export_range(6, 48, 1) var num_vertices: int = 8:
	set(value):
		num_vertices = value
		if is_inside_tree():
			_initialize_vertices()

@export_range(0.0, 0.25, 0.005) var outline_thickness: float = 0.03
#endregion

#region Physics Configuration
@export_group("Physics")
@export var gravity: float = 9.8
@export var spring_stiffness: float = 300.0
@export var damping: float = 8.0
@export var internal_pressure: float = 30.0
@export var ground_y: float = 0.0
@export var ground_bounce: float = 0.2
@export var ground_friction: float = 0.7
#endregion

#region Stability
@export_group("Simulation")
@export var physics_substeps: int = 8
@export var max_velocity: float = 10.0
#endregion

#region Movement
@export_group("Movement")
@export var auto_jump: bool = true
@export var jump_interval: float = 1.5
@export var jump_strength: float = 15.0
@export var roll_strength: float = 40.0

enum RollMode { TANGENTIAL, GRADIENT }
@export var roll_mode: RollMode = RollMode.TANGENTIAL
#endregion

#region Eye Animation
@export_group("Eyes")
@export var enable_blinking: bool = true
@export var blink_interval_min: float = 2.0
@export var blink_interval_max: float = 4.0
@export var blink_duration: float = 0.12
#endregion

#region Mesh Smoothing
@export_group("Rendering")
@export_range(2, 10, 1) var curve_subdivisions: int = 6
@export_range(0, 8, 1) var curve_smooth_passes: int = 2
@export_range(0.0, 1.0, 0.05) var curve_smooth_strength: float = 0.6
#endregion

#region Internal State
var _center: Vector2 = Vector2.ZERO
var _vertex_positions: PackedVector2Array
var _vertex_velocities: PackedVector2Array
var _vertices_grounded: Array[bool] = []
var _rest_length_between_neighbors: float = 0.0
var _shader_material: ShaderMaterial
var _jump_timer: float = 0.0
var _is_on_ground: bool = false
var _roll_input: float = 0.0

# Eye rendering
var _eyes_mesh: MeshInstance3D
var _eyes_material: StandardMaterial3D
var _eyes_texture_open: Texture2D
var _eyes_texture_closed: Texture2D
var _force_eyes_closed: bool = false
var _eyes_currently_closed: bool = false
var _blink_timer: float = 0.0
var _next_blink_time: float = 0.0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()

# Body rotation tracking
var _body_rotation_angle: float = 0.0
var _reference_angle: float = 0.0
#endregion


func _ready() -> void:
	_initialize_vertices()
	_setup_mesh_and_shader()
	_reference_angle = _calculate_reference_angle()
	_random.randomize()
	_schedule_next_blink()
	_create_eyes()


func _physics_process(delta: float) -> void:
	_run_physics_simulation(delta)
	_update_body_rotation(delta)
	_update_shader_parameters()
	_rebuild_visual_mesh()
	_update_eyes(delta)
	_handle_auto_jump(delta)


#region Initialization
func _initialize_vertices() -> void:
	_vertex_positions.resize(num_vertices)
	_vertex_velocities.resize(num_vertices)
	_vertices_grounded.resize(num_vertices)

	# Place vertices in a circle around center
	for i in num_vertices:
		var angle: float = TAU * float(i) / float(num_vertices)
		var offset := Vector2(cos(angle), sin(angle)) * radius
		_vertex_positions[i] = _center + offset
		_vertex_velocities[i] = Vector2.ZERO
		_vertices_grounded[i] = false

	# Calculate rest length between adjacent vertices
	if num_vertices > 1:
		_rest_length_between_neighbors = (_vertex_positions[0] - _vertex_positions[1]).length()


func _setup_mesh_and_shader() -> void:
	mesh = ArrayMesh.new()
	_shader_material = ShaderMaterial.new()
	_shader_material.shader = _create_blob_shader()
	_shader_material.set_shader_parameter("blob_color", blob_color)
	_shader_material.set_shader_parameter("rim_color", rim_color)
	_shader_material.set_shader_parameter("center_pos", _center)
	_shader_material.set_shader_parameter("blob_radius", radius)
	_shader_material.set_shader_parameter("inner_outline", outline_thickness)
	material_override = _shader_material
	_rebuild_visual_mesh()
#endregion

#region Shader
func _create_blob_shader() -> Shader:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled;

uniform vec4 blob_color : source_color;
uniform vec4 rim_color : source_color;
uniform vec2 center_pos;
uniform float blob_radius = 0.5;
uniform float jelly_roughness = 0.12;
uniform float jelly_specular = 0.7;
uniform float rim_strength = 0.8;
uniform float inner_glow = 0.12;
uniform vec2 light_dir_2d = vec2(-0.6, 0.8);
uniform float toon_shade = 0.22;
uniform float outline_strength = 0.35;
uniform float inner_outline = 0.03;
uniform float gloss_strength = 0.55;
uniform float gloss_emission = 0.08;

varying vec2 vertex_xy;
varying float vertex_edge;

void vertex() {
	vertex_xy = VERTEX.xy;
	vertex_edge = UV.x;
}

void fragment() {
	NORMAL = vec3(0.0, 0.0, 1.0);
	
	float r = max(blob_radius, 0.001);
	vec2 p = (vertex_xy - center_pos) / r;
	float distance_from_center = clamp(length(p), 0.0, 1.0);
	float thickness = smoothstep(1.0, 0.0, distance_from_center);
	
	// Base color with thickness gradient
	vec3 base = blob_color.rgb;
	vec3 color = base * (0.80 + 0.30 * thickness);
	
	// Edge outline
	float edge = smoothstep(0.86, 1.0, distance_from_center);
	color = mix(color, color * 0.55, edge * outline_strength);
	color = mix(color, rim_color.rgb, edge * 0.35);
	
	// Toon shading
	vec2 light_direction = normalize(light_dir_2d);
	vec2 perpendicular = vec2(-light_direction.y, light_direction.x);
	float light_amount = dot(p, light_direction);
	float shade = smoothstep(-0.15, 0.35, light_amount);
	color *= (1.0 - toon_shade) + toon_shade * shade;
	
	// Glossy highlights
	float ht = (light_amount - 0.38) / 0.38;
	float hu = (dot(p, perpendicular) + 0.06) / 0.26;
	float h1 = 1.0 - smoothstep(1.0, 1.22, ht * ht + hu * hu);
	
	float ht2 = (light_amount - 0.54) / 0.20;
	float hu2 = (dot(p, perpendicular) + 0.18) / 0.14;
	float h2 = 1.0 - smoothstep(1.0, 1.22, ht2 * ht2 + hu2 * hu2);
	
	float ht3 = (light_amount - 0.62) / 0.14;
	float hu3 = (dot(p, perpendicular) - 0.00) / 0.10;
	float h3 = 1.0 - smoothstep(1.0, 1.22, ht3 * ht3 + hu3 * hu3);
	
	float highlight = (h1 * 0.9 + h2 * 0.45 + h3 * 0.28);
	highlight *= smoothstep(1.0, 0.70, distance_from_center) * thickness;
	color = mix(color, vec3(1.0), clamp(highlight * gloss_strength, 0.0, 1.0));
	
	// Inner stroke
	float stroke_width = clamp(inner_outline, 0.0, 0.25);
	float feather = max(0.004, stroke_width * 0.25);
	float ring = smoothstep(1.0 - stroke_width, 1.0 - stroke_width + feather, vertex_edge);
	color = mix(color, vec3(0.0), ring);
	
	ALBEDO = color;
	EMISSION = base * (thickness * inner_glow) + vec3(1.0) * (highlight * gloss_emission);
	ROUGHNESS = jelly_roughness;
	SPECULAR = jelly_specular;
	ALPHA = clamp(blob_color.a, 0.15, 0.95);
}
"""
	return shader
#endregion

#region Eyes
func _create_eyes() -> void:
	if is_instance_valid(_eyes_mesh):
		_eyes_mesh.queue_free()

	_eyes_mesh = MeshInstance3D.new()
	_eyes_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_eyes_mesh)

	var quad := QuadMesh.new()
	quad.size = Vector2(radius * 0.9, radius * 0.45)
	_eyes_mesh.mesh = quad

	_eyes_material = StandardMaterial3D.new()
	_eyes_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_eyes_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_eyes_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_eyes_material.no_depth_test = true
	_eyes_material.render_priority = 10
	
	_eyes_texture_open = _generate_eyes_texture(512, 256, false)
	_eyes_texture_closed = _generate_eyes_texture(512, 256, true)
	_eyes_material.albedo_texture = _eyes_texture_open
	_eyes_mesh.material_override = _eyes_material


func _update_eyes(delta: float) -> void:
	if not is_instance_valid(_eyes_mesh):
		return

	_process_blinking(delta)
	_update_eye_texture()
	_position_eyes()


func _position_eyes() -> void:
	# Position eyes on blob face with body rotation
	var eye_offset := Vector2(0.0, radius * 0.18).rotated(_body_rotation_angle)
	_eyes_mesh.position = Vector3(_center.x + eye_offset.x, _center.y + eye_offset.y, 0.06)

	# Billboard to camera
	var camera := get_viewport().get_camera_3d()
	if camera:
		_eyes_mesh.look_at(camera.global_transform.origin, Vector3.UP)
		_eyes_mesh.rotate_y(PI)
	
	# Apply body rotation
	_eyes_mesh.rotate_object_local(Vector3(0.0, 0.0, 1.0), _body_rotation_angle)


func _process_blinking(delta: float) -> void:
	if _force_eyes_closed or not enable_blinking:
		_blink_timer = 0.0
		_next_blink_time = 0.0
		return

	if _blink_timer > 0.0:
		_blink_timer -= delta
		return

	if _next_blink_time <= 0.0:
		_schedule_next_blink()
		return

	_next_blink_time -= delta
	if _next_blink_time <= 0.0:
		_blink_timer = max(0.03, blink_duration)
		_schedule_next_blink()


func _schedule_next_blink() -> void:
	if blink_interval_max <= 0.0:
		_next_blink_time = 0.0
		return
	var min_interval: float = max(0.05, blink_interval_min)
	var max_interval: float = max(min_interval, blink_interval_max)
	_next_blink_time = _random.randf_range(min_interval, max_interval)


func _update_eye_texture() -> void:
	var should_close := _force_eyes_closed or (_blink_timer > 0.0)
	if should_close == _eyes_currently_closed:
		return
	_eyes_currently_closed = should_close
	if _eyes_material:
		_eyes_material.albedo_texture = _eyes_texture_closed if _eyes_currently_closed else _eyes_texture_open


func _generate_eyes_texture(width: int, height: int, closed: bool) -> Texture2D:
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))

	var left_center_x: float = width * 0.33
	var right_center_x: float = width * 0.67
	var center_y: float = height * (0.52 if not closed else 0.54)

	if closed:
		var line_length: float = height * 0.18
		var thickness: int = max(1, int(height * 0.03))
		_draw_horizontal_line(image, Vector2(left_center_x, center_y), line_length, thickness, Color.BLACK)
		_draw_horizontal_line(image, Vector2(right_center_x, center_y), line_length, thickness, Color.BLACK)
	else:
		var outer_radius: float = height * 0.32
		var ring_thickness: float = height * 0.045
		var pupil_radius: float = height * 0.13
		var pupil_offset := Vector2(outer_radius * 0.22, -outer_radius * 0.12)
		var highlight_radius: float = height * 0.035
		var highlight_offset := Vector2(pupil_radius * 0.45, -pupil_radius * 0.45)
		
		_draw_eye(image, Vector2(left_center_x, center_y), outer_radius, ring_thickness, 
				  pupil_radius, pupil_offset, highlight_radius, highlight_offset)
		_draw_eye(image, Vector2(right_center_x, center_y), outer_radius, ring_thickness, 
				  pupil_radius, pupil_offset, highlight_radius, highlight_offset)

	return ImageTexture.create_from_image(image)


func _draw_eye(img: Image, center: Vector2, outer_r: float, ring_t: float, 
			   pupil_r: float, pupil_off: Vector2, highlight_r: float, highlight_off: Vector2) -> void:
	_draw_ring(img, center, outer_r, ring_t, Color.BLACK)
	_draw_filled_circle(img, center, outer_r - ring_t, Color.WHITE)
	var pupil_center := center + pupil_off
	_draw_filled_circle(img, pupil_center, pupil_r, Color.BLACK)
	_draw_filled_circle(img, pupil_center + highlight_off, highlight_r, Color.WHITE)


func _draw_horizontal_line(img: Image, center: Vector2, half_length: float, thickness: int, color: Color) -> void:
	var x_start: int = int(center.x - half_length)
	var x_end: int = int(center.x + half_length)
	var y: int = int(center.y)
	
	for dy in range(-thickness, thickness + 1):
		var yy := y + dy
		if yy < 0 or yy >= img.get_height():
			continue
		for xx in range(x_start, x_end + 1):
			if xx < 0 or xx >= img.get_width():
				continue
			img.set_pixel(xx, yy, color)


func _draw_ring(img: Image, center: Vector2, radius: float, thickness: float, color: Color) -> void:
	var bounds := _get_circle_bounds(img, center, radius)
	var radius_squared: float = radius * radius
	var inner_radius: float = max(radius - thickness, 0.0)
	var inner_squared: float = inner_radius * inner_radius
	
	for y in range(bounds.min_y, bounds.max_y + 1):
		for x in range(bounds.min_x, bounds.max_x + 1):
			var dist_squared := _distance_squared(Vector2(x, y), center)
			if dist_squared <= radius_squared and dist_squared >= inner_squared:
				img.set_pixel(x, y, color)


func _draw_filled_circle(img: Image, center: Vector2, radius: float, color: Color) -> void:
	var bounds := _get_circle_bounds(img, center, radius)
	var radius_squared: float = radius * radius
	
	for y in range(bounds.min_y, bounds.max_y + 1):
		for x in range(bounds.min_x, bounds.max_x + 1):
			if _distance_squared(Vector2(x, y), center) <= radius_squared:
				img.set_pixel(x, y, color)


func _get_circle_bounds(img: Image, center: Vector2, radius: float) -> Dictionary:
	return {
		"min_x": clampi(int(floor(center.x - radius - 1)), 0, img.get_width() - 1),
		"max_x": clampi(int(ceil(center.x + radius + 1)), 0, img.get_width() - 1),
		"min_y": clampi(int(floor(center.y - radius - 1)), 0, img.get_height() - 1),
		"max_y": clampi(int(ceil(center.y + radius + 1)), 0, img.get_height() - 1)
	}


func _distance_squared(a: Vector2, b: Vector2) -> float:
	var dx := a.x - b.x
	var dy := a.y - b.y
	return dx * dx + dy * dy
#endregion

#region Physics Simulation
func _run_physics_simulation(delta: float) -> void:
	var substep_delta: float = delta / float(max(physics_substeps, 1))
	for _step in physics_substeps:
		_simulate_physics_step(substep_delta)


func _simulate_physics_step(delta: float) -> void:
	var vertex_count: int = num_vertices
	if vertex_count < 3:
		return

	_update_center_position(vertex_count)
	var pressure_force := _calculate_pressure_force(vertex_count)
	_apply_forces_to_vertices(vertex_count, pressure_force, delta)
	_integrate_velocities(vertex_count, delta)
	_apply_distance_constraints(vertex_count)


func _update_center_position(vertex_count: int) -> void:
	var center_sum := Vector2.ZERO
	for i in vertex_count:
		center_sum += _vertex_positions[i]
	_center = center_sum / float(vertex_count)


func _calculate_pressure_force(vertex_count: int) -> float:
	var current_area: float = 0.0
	for i in vertex_count:
		var j: int = (i + 1) % vertex_count
		current_area += _vertex_positions[i].x * _vertex_positions[j].y
		current_area -= _vertex_positions[j].x * _vertex_positions[i].y
	current_area = abs(current_area) * 0.5
	
	var rest_area: float = PI * radius * radius
	return internal_pressure * (rest_area - current_area) / max(rest_area, 0.001)


func _apply_forces_to_vertices(vertex_count: int, pressure_force: float, delta: float) -> void:
	for i in vertex_count:
		var force := Vector2.ZERO
		
		# Gravity
		force.y -= gravity
		
		# Spring to center
		var to_center := _center - _vertex_positions[i]
		var distance_to_center: float = to_center.length()
		if distance_to_center > 0.0001:
			var displacement: float = distance_to_center - radius
			force += to_center.normalized() * displacement * spring_stiffness
		
		# Springs to neighbors
		for offset in [-1, 1]:
			var neighbor_index: int = (i + offset + vertex_count) % vertex_count
			var to_neighbor := _vertex_positions[neighbor_index] - _vertex_positions[i]
			var distance: float = to_neighbor.length()
			if distance > 0.0001:
				var displacement: float = distance - _rest_length_between_neighbors
				force += to_neighbor.normalized() * displacement * spring_stiffness
		
		# Pressure (push outward)
		var outward := _vertex_positions[i] - _center
		if outward.length() > 0.0001:
			force += outward.normalized() * pressure_force
		
		# Damping
		force -= _vertex_velocities[i] * damping
		
		# Rolling input
		if _roll_input != 0.0:
			force += _calculate_roll_force(i)
		
		# Integrate velocity
		_vertex_velocities[i] += force * delta


func _calculate_roll_force(vertex_index: int) -> Vector2:
	match roll_mode:
		RollMode.TANGENTIAL:
			var radius_vector := _vertex_positions[vertex_index] - _center
			var distance: float = radius_vector.length()
			if distance > 0.0001:
				var tangent := Vector2(-radius_vector.y, radius_vector.x) / distance
				return tangent * (-_roll_input) * roll_strength
			return Vector2.ZERO
		
		RollMode.GRADIENT:
			var denominator: float = max(radius, 0.001)
			var height_factor: float = clamp((_vertex_positions[vertex_index].y - _center.y) / denominator, -1.0, 1.0)
			return Vector2(_roll_input * roll_strength * height_factor, 0.0)
		
		_:
			return Vector2.ZERO


func _integrate_velocities(vertex_count: int, delta: float) -> void:
	var ground_local: float = ground_y - global_position.y
	var grounded_count: int = 0
	
	for i in vertex_count:
		# Clamp velocity
		var speed: float = _vertex_velocities[i].length()
		if speed > max_velocity:
			_vertex_velocities[i] = _vertex_velocities[i] / speed * max_velocity
		
		# Update position
		_vertex_positions[i] += _vertex_velocities[i] * delta
		
		# Ground collision
		_vertices_grounded[i] = false
		if _vertex_positions[i].y < ground_local:
			_vertex_positions[i].y = ground_local
			if _vertex_velocities[i].y < 0.0:
				_vertex_velocities[i].y = -_vertex_velocities[i].y * ground_bounce
			_vertex_velocities[i].x *= ground_friction
			_vertices_grounded[i] = true
			grounded_count += 1
	
	_is_on_ground = grounded_count >= 3


func _apply_distance_constraints(vertex_count: int) -> void:
	var ground_local: float = ground_y - global_position.y
	
	# Run multiple iterations for stability
	for _iteration in 3:
		for i in vertex_count:
			for offset in [-1, 1]:
				var neighbor_index: int = (i + offset + vertex_count) % vertex_count
				var difference := _vertex_positions[neighbor_index] - _vertex_positions[i]
				var distance: float = difference.length()
				
				if distance > 0.0001:
					var error: float = distance - _rest_length_between_neighbors
					var correction := difference.normalized() * error * 0.5
					
					# Move vertices toward each other
					_vertex_positions[i] += correction * 0.5
					_vertex_positions[neighbor_index] -= correction * 0.5
					
					# Adjust velocities
					var velocity_along := (_vertex_velocities[i] - _vertex_velocities[neighbor_index]).dot(difference.normalized())
					_vertex_velocities[i] -= difference.normalized() * velocity_along * 0.25
					_vertex_velocities[neighbor_index] += difference.normalized() * velocity_along * 0.25
		
		# Re-enforce ground
		for i in vertex_count:
			if _vertex_positions[i].y < ground_local:
				_vertex_positions[i].y = ground_local
				if _vertex_velocities[i].y < 0.0:
					_vertex_velocities[i].y = 0.0
#endregion

#region Mesh Rendering
func _rebuild_visual_mesh() -> void:
	var vertex_count: int = num_vertices
	if vertex_count < 3:
		return

	var curve_points := _generate_smooth_curve()
	var point_count: int = curve_points.size()
	if point_count < 3:
		return

	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	# Center vertex
	vertices.append(Vector3(_center.x, _center.y, 0.0))
	uvs.append(Vector2(0.0, 0.0))

	# Perimeter vertices
	for i in point_count:
		var point := curve_points[i]
		vertices.append(Vector3(point.x, point.y, 0.0))
		uvs.append(Vector2(1.0, 0.0))

	# Triangle fan from center
	for i in point_count:
		indices.append(0)
		indices.append(1 + i)
		indices.append(1 + ((i + 1) % point_count))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var array_mesh := mesh as ArrayMesh
	array_mesh.clear_surfaces()
	array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func _generate_smooth_curve() -> PackedVector2Array:
	var vertex_count: int = num_vertices
	var result := PackedVector2Array()
	var ground_local: float = to_local(Vector3(0.0, ground_y, 0.0)).y

	for i in vertex_count:
		# Get 4 control points for Catmull-Rom spline
		var p0 := _vertex_positions[(i - 1 + vertex_count) % vertex_count]
		var p1 := _vertex_positions[i]
		var p2 := _vertex_positions[(i + 1) % vertex_count]
		var p3 := _vertex_positions[(i + 2) % vertex_count]

		# Generate interpolated points between p1 and p2
		for j in curve_subdivisions:
			var t: float = float(j) / float(curve_subdivisions)
			var point := _catmull_rom_interpolate(p0, p1, p2, p3, t)
			
			# Clamp to ground
			if point.y < ground_local:
				point.y = ground_local
			result.append(point)

	# Smooth to remove kinks
	if curve_smooth_passes > 0 and curve_smooth_strength > 0.0 and result.size() >= 5:
		result = _smooth_curve(result, ground_local, curve_smooth_passes, curve_smooth_strength)

	return result


func _smooth_curve(points: PackedVector2Array, ground_local: float, passes: int, strength: float) -> PackedVector2Array:
	var smooth_factor: float = clamp(strength, 0.0, 1.0)
	var output := points
	
	for _pass in passes:
		var temp := PackedVector2Array()
		temp.resize(output.size())
		
		for i in output.size():
			var previous := output[(i - 1 + output.size()) % output.size()]
			var current := output[i]
			var next := output[(i + 1) % output.size()]
			var average := (previous + current + next) * (1.0 / 3.0)
			var smoothed := current.lerp(average, smooth_factor)
			
			# Clamp to ground
			if smoothed.y < ground_local:
				smoothed.y = ground_local
			temp[i] = smoothed
		
		output = temp
	
	return output


func _catmull_rom_interpolate(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2: float = t * t
	var t3: float = t2 * t

	return 0.5 * (
		(2.0 * p1) +
		(-p0 + p2) * t +
		(2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 +
		(-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)
#endregion

#region Body Rotation
func _calculate_reference_angle() -> float:
	if num_vertices < 1 or _vertex_positions.size() < 1:
		return 0.0
	var relative_position := _vertex_positions[0] - _center
	if relative_position.length() <= 0.0001:
		return 0.0
	return atan2(relative_position.y, relative_position.x)


func _update_body_rotation(delta: float) -> void:
	if num_vertices < 1 or _vertex_positions.size() < 1:
		_body_rotation_angle = 0.0
		return
	
	var relative_position := _vertex_positions[0] - _center
	if relative_position.length() <= 0.0001:
		return
	
	var current_angle := atan2(relative_position.y, relative_position.x)
	var target_angle := wrapf(current_angle - _reference_angle, -PI, PI)
	_body_rotation_angle = lerp_angle(_body_rotation_angle, target_angle, clamp(delta * 10.0, 0.0, 1.0))
#endregion

#region Auto Jump
func _handle_auto_jump(delta: float) -> void:
	if not auto_jump or not _is_on_ground:
		return
	
	_jump_timer += delta
	if _jump_timer >= jump_interval:
		_jump_timer = 0.0
		_do_jump()
#endregion

#region Shader Updates
func _update_shader_parameters() -> void:
	if _shader_material:
		_shader_material.set_shader_parameter("center_pos", _center)
		_shader_material.set_shader_parameter("blob_radius", radius)
		_shader_material.set_shader_parameter("inner_outline", outline_thickness)
#endregion

#region Public API
func apply_impulse(impulse: Vector2) -> void:
	for i in num_vertices:
		_vertex_velocities[i] += impulse


func set_roll_input(input_value: float) -> void:
	_roll_input = clamp(input_value, -1.0, 1.0)


func set_eyes_closed(closed: bool) -> void:
	_force_eyes_closed = closed


func set_blob_color(color: Color) -> void:
	blob_color = color
	if _shader_material:
		_shader_material.set_shader_parameter("blob_color", blob_color)


func set_rim_color(color: Color) -> void:
	rim_color = color
	if _shader_material:
		_shader_material.set_shader_parameter("rim_color", rim_color)


func _do_jump() -> void:
	# Apply upward impulse to vertices at or below center
	for i in num_vertices:
		if _vertex_positions[i].y <= _center.y:
			_vertex_velocities[i].y += jump_strength
	_is_on_ground = false
#endregion
