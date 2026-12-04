extends HBoxContainer

@export var slots: Array[InventorySlot] = []

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1, KEY_KP_1:
				select_slot_number(1)
			KEY_2, KEY_KP_2:
				select_slot_number(2)
			KEY_3, KEY_KP_3:
				select_slot_number(3)

func select_slot_number(number: int) -> void:
	for slot in slots:
		if slot != null:
			slot.is_selected = (slot.slot_number == number)
