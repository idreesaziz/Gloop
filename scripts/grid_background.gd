extends MeshInstance3D
class_name GridBackground

## Procedural grid background shader for visualizing 2D game space.
## Renders a world-space aligned grid with major and minor lines.

## Visual configuration
@export_group("Colors")
@export var base_color: Color = Color("#0F1216")
@export var line_color: Color = Color("#2D3640")
@export var major_line_color: Color = Color("#2E3842")

@export_group("Grid")
@export var grid_cell_size: float = 1.0
@export var major_line_interval: int = 5
@export_range(0.001, 0.2, 0.001) var line_thickness: float = 0.03


func _ready() -> void:
	_setup_mesh()
	_setup_material()


## Create a simple quad mesh if none exists
func _setup_mesh() -> void:
	if mesh == null:
		var quad := QuadMesh.new()
		quad.size = Vector2(50, 30)
		mesh = quad


## Apply procedural grid shader
func _setup_material() -> void:
	var material := ShaderMaterial.new()
	material.shader = _create_grid_shader()
	material.set_shader_parameter("base_color", base_color)
	material.set_shader_parameter("line_color", line_color)
	material.set_shader_parameter("major_line_color", major_line_color)
	material.set_shader_parameter("grid_size", grid_cell_size)
	material.set_shader_parameter("major_every", major_line_interval)
	material.set_shader_parameter("line_thickness", line_thickness)
	material_override = material


## Create shader that renders world-space aligned grid
func _create_grid_shader() -> Shader:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 base_color : source_color;
uniform vec4 line_color : source_color;
uniform vec4 major_line_color : source_color;
uniform float grid_size = 1.0;
uniform int major_every = 5;
uniform float line_thickness = 0.03;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float calculate_grid_line(float coordinate, float thickness) {
	// Distance from nearest grid line (0.0 at line, 0.5 between lines)
	float fractional = abs(fract(coordinate) - 0.5) * 2.0;
	return 1.0 - smoothstep(thickness, thickness * 1.5, fractional);
}

void fragment() {
	float cell_size = max(grid_size, 0.001);
	vec2 grid_coords = world_position.xy / cell_size;

	// Regular grid lines
	float line_x = calculate_grid_line(grid_coords.x, line_thickness);
	float line_y = calculate_grid_line(grid_coords.y, line_thickness);
	float regular_lines = max(line_x, line_y);
	
	// Major grid lines (every N cells)
	float major_interval = float(max(major_every, 1));
	vec2 major_coords = grid_coords / major_interval;
	float major_x = calculate_grid_line(major_coords.x, line_thickness * 1.35);
	float major_y = calculate_grid_line(major_coords.y, line_thickness * 1.35);
	float major_lines = max(major_x, major_y);

	// Composite color
	vec3 color = base_color.rgb;
	color = mix(color, line_color.rgb, regular_lines * line_color.a);
	color = mix(color, major_line_color.rgb, major_lines * major_line_color.a);

	ALBEDO = color;
	ALPHA = 1.0;
}
"""
	return shader
