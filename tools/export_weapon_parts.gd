extends SceneTree

func _initialize() -> void:
	var catalog := []
	for id in Items.WEAPONS.size():
		var weapon: Dictionary = Items.WEAPONS[id]
		if id == Items.PORT_ONE or weapon.rarity < 0:
			continue
		var parts := []
		for part: Array in weapon.parts:
			var size: Vector3 = part[1]
			var pos: Vector3 = part[2]
			var color: Color = part[3]
			var rot: Vector3 = part[4] if part.size() > 4 else Vector3.ZERO
			parts.append([part[0], [size.x, size.y, size.z], [pos.x, pos.y, pos.z], color.to_html(false), [rot.x, rot.y, rot.z]])
		catalog.append([id, weapon.name, parts])
		var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Pass the output JSON path after --")
		quit(1)
		return
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if file == null:
		push_error("Could not write weapon parts to " + args[0])
		quit(1)
		return
	file.store_string(JSON.stringify(catalog))
	quit()
