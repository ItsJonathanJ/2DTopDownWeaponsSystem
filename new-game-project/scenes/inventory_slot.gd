extends PanelContainer
class_name InventorySlot

@export var slot_number: int = 1
@export var glow_color: Color = Color(1.0, 0.85, 0.2, 1.0)
@export var border_width: int = 3

var is_selected: bool = false:
	set(value):
		is_selected = value
		_update_glow()

@onready var glow_border: Panel = $GlowBorder

func _ready() -> void:
	_setup_glow_style()
	_update_glow()

func _setup_glow_style() -> void:
	if glow_border == null:
		return
	glow_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow_border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.border_color = glow_color
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(4)
	glow_border.add_theme_stylebox_override("panel", style)

func _update_glow() -> void:
	if glow_border != null:
		glow_border.visible = is_selected
