extends HSlider

@export var bus_name: String = "SFX"
@export var default_linear_volume: float = 0.5

var _bus_index: int = -1


func _ready() -> void:
	_bus_index = AudioServer.get_bus_index(bus_name)
	if _bus_index == -1:
		push_warning("Audio bus not found: %s" % bus_name)
		return

	value = default_linear_volume
	_set_bus_volume(value)

	if not value_changed.is_connected(_on_value_changed):
		value_changed.connect(_on_value_changed)


func _on_volume_changed(new_value: float) -> void:
	_set_bus_volume(new_value)


func _on_value_changed(new_value: float) -> void:
	_set_bus_volume(new_value)


func _set_bus_volume(new_value: float) -> void:
	if _bus_index < 0:
		_bus_index = AudioServer.get_bus_index(bus_name)
	if _bus_index < 0:
		return
	if new_value <= 0.0001:
		AudioServer.set_bus_mute(_bus_index, true)
		AudioServer.set_bus_volume_db(_bus_index, -80.0)
	else:
		AudioServer.set_bus_mute(_bus_index, false)
		AudioServer.set_bus_volume_db(_bus_index, linear_to_db(new_value))
