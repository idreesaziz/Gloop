extends Control
class_name PhysicsTuningUI

## Debug UI overlay for real-time physics parameter tuning.
## Connects to a SoftBodyBlob instance and updates parameters via sliders.

@export var blob_path: NodePath

## UI element references
@onready var _blob: Node3D = get_node(blob_path)

# Sliders
@onready var _vertices_slider: HSlider = %VerticesSlider
@onready var _roll_slider: HSlider = %RollSlider
@onready var _spring_slider: HSlider = %SpringSlider
@onready var _pressure_slider: HSlider = %PressureSlider
@onready var _damping_slider: HSlider = %DampingSlider
@onready var _smooth_passes_slider: HSlider = %SmoothPassesSlider
@onready var _smooth_strength_slider: HSlider = %SmoothStrengthSlider

# Value labels
@onready var _vertices_value: Label = %VerticesValue
@onready var _roll_value: Label = %RollValue
@onready var _spring_value: Label = %SpringValue
@onready var _pressure_value: Label = %PressureValue
@onready var _damping_value: Label = %DampingValue
@onready var _smooth_passes_value: Label = %SmoothPassesValue
@onready var _smooth_strength_value: Label = %SmoothStrengthValue

# Options
@onready var _roll_mode_option: OptionButton = %RollModeOption


func _ready() -> void:
	_setup_vertices_slider()
	_setup_roll_slider()
	_setup_spring_slider()
	_setup_pressure_slider()
	_setup_damping_slider()
	_setup_smooth_passes_slider()
	_setup_smooth_strength_slider()
	_setup_roll_mode_option()
	_refresh_all_labels()


## Setup slider ranges and connect signals
func _setup_vertices_slider() -> void:
	_vertices_slider.min_value = 6
	_vertices_slider.max_value = 48
	_vertices_slider.step = 1
	_vertices_slider.value = _blob.num_vertices
	_vertices_slider.value_changed.connect(_on_vertices_changed)


func _setup_roll_slider() -> void:
	_roll_slider.min_value = 0
	_roll_slider.max_value = 120
	_roll_slider.step = 1
	_roll_slider.value = _blob.roll_strength
	_roll_slider.value_changed.connect(_on_roll_changed)


func _setup_spring_slider() -> void:
	_spring_slider.min_value = 0
	_spring_slider.max_value = 800
	_spring_slider.step = 5
	_spring_slider.value = _blob.spring_stiffness
	_spring_slider.value_changed.connect(_on_spring_changed)


func _setup_pressure_slider() -> void:
	_pressure_slider.min_value = 0
	_pressure_slider.max_value = 80
	_pressure_slider.step = 1
	_pressure_slider.value = _blob.internal_pressure
	_pressure_slider.value_changed.connect(_on_pressure_changed)


func _setup_damping_slider() -> void:
	_damping_slider.min_value = 0
	_damping_slider.max_value = 20
	_damping_slider.step = 0.5
	_damping_slider.value = _blob.damping
	_damping_slider.value_changed.connect(_on_damping_changed)


func _setup_smooth_passes_slider() -> void:
	_smooth_passes_slider.min_value = 0
	_smooth_passes_slider.max_value = 8
	_smooth_passes_slider.step = 1
	_smooth_passes_slider.value = _blob.curve_smooth_passes
	_smooth_passes_slider.value_changed.connect(_on_smooth_passes_changed)


func _setup_smooth_strength_slider() -> void:
	_smooth_strength_slider.min_value = 0.0
	_smooth_strength_slider.max_value = 1.0
	_smooth_strength_slider.step = 0.05
	_smooth_strength_slider.value = _blob.curve_smooth_strength
	_smooth_strength_slider.value_changed.connect(_on_smooth_strength_changed)


func _setup_roll_mode_option() -> void:
	_roll_mode_option.clear()
	_roll_mode_option.add_item("Tangential", 0)
	_roll_mode_option.add_item("Gradient", 1)
	_roll_mode_option.selected = int(_blob.roll_mode)
	_roll_mode_option.item_selected.connect(_on_roll_mode_selected)


## Update all value labels with current blob parameters
func _refresh_all_labels() -> void:
	_vertices_value.text = str(int(_blob.num_vertices))
	_roll_value.text = str(int(_blob.roll_strength))
	_spring_value.text = str(int(_blob.spring_stiffness))
	_pressure_value.text = str(int(_blob.internal_pressure))
	_damping_value.text = String.num(_blob.damping, 1)
	_smooth_passes_value.text = str(int(_blob.curve_smooth_passes))
	_smooth_strength_value.text = String.num(_blob.curve_smooth_strength, 2)


## Slider change callbacks
func _on_vertices_changed(value: float) -> void:
	_blob.num_vertices = int(round(value))
	_refresh_all_labels()


func _on_roll_changed(value: float) -> void:
	_blob.roll_strength = value
	_refresh_all_labels()


func _on_spring_changed(value: float) -> void:
	_blob.spring_stiffness = value
	_refresh_all_labels()


func _on_pressure_changed(value: float) -> void:
	_blob.internal_pressure = value
	_refresh_all_labels()


func _on_damping_changed(value: float) -> void:
	_blob.damping = value
	_refresh_all_labels()


func _on_smooth_passes_changed(value: float) -> void:
	_blob.curve_smooth_passes = int(round(value))
	_refresh_all_labels()


func _on_smooth_strength_changed(value: float) -> void:
	_blob.curve_smooth_strength = value
	_refresh_all_labels()


func _on_roll_mode_selected(index: int) -> void:
	var mode_id := _roll_mode_option.get_item_id(index)
	_blob.roll_mode = mode_id
