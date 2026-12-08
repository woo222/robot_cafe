extends Node2D

const SimulationCoreScript = preload("res://scripts/simulation/simulation_core.gd")
const BlockCatalogScript = preload("res://scripts/simulation/block_catalog.gd")
const FurnitureItemScript = preload("res://scripts/world/furniture_item.gd")
const EMPTY_CAFE_SHELL: Texture2D = preload("res://assets/world/empty-cafe-shell-v1.png")
const R01_WALK_SE: Texture2D = preload("res://assets/characters/r01/r01-walk-se-game-v1.png")
const CUSTOMER_01_WALK_NW: Texture2D = preload("res://assets/characters/customers/customer-01-walk-nw-game-v1.png")
const CUSTOMER_01_SEATED: Texture2D = preload("res://assets/characters/customers/customer-01-seated-game-v1.png")
const DINING_SEAT_OFFSETS: Array[Vector2] = [
	Vector2(-70, -38),
	Vector2(70, -38),
	Vector2(-62, -98),
	Vector2(62, -98),
]
const FURNITURE_TEXTURES := {
	"cup_shelf": preload("res://assets/furniture/objects/cup-shelf.png"),
	"espresso_station": preload("res://assets/furniture/objects/espresso-station.png"),
	"pos_counter": preload("res://assets/furniture/objects/pos-counter.png"),
	"pickup_counter": preload("res://assets/furniture/objects/pickup-counter.png"),
	"call_device": preload("res://assets/furniture/objects/call-device.png"),
	"dining_set": preload("res://assets/furniture/objects/dining-set.png"),
}
const POS_ROTATIONS: Array[Texture2D] = [
	preload("res://assets/furniture/rotations/pos-counter/direction-0.png"),
	preload("res://assets/furniture/rotations/pos-counter/direction-1.png"),
	preload("res://assets/furniture/rotations/pos-counter/direction-2.png"),
	preload("res://assets/furniture/rotations/pos-counter/direction-3.png"),
]
const PICKUP_ROTATIONS: Array[Texture2D] = [
	preload("res://assets/furniture/rotations/pickup-counter/direction-0.png"),
	preload("res://assets/furniture/rotations/pickup-counter/direction-1.png"),
	preload("res://assets/furniture/rotations/pickup-counter/direction-2.png"),
	preload("res://assets/furniture/rotations/pickup-counter/direction-3.png"),
]
const SHELF_ROTATIONS: Array[Texture2D] = [
	preload("res://assets/furniture/rotations/cup-shelf/direction-0.png"),
	preload("res://assets/furniture/rotations/cup-shelf/direction-1.png"),
	preload("res://assets/furniture/rotations/cup-shelf/direction-2.png"),
	preload("res://assets/furniture/rotations/cup-shelf/direction-3.png"),
]
const ESPRESSO_ROTATIONS: Array[Texture2D] = [
	preload("res://assets/furniture/rotations/espresso-station/direction-0.png"),
	preload("res://assets/furniture/rotations/espresso-station/direction-1.png"),
	preload("res://assets/furniture/rotations/espresso-station/direction-2.png"),
	preload("res://assets/furniture/rotations/espresso-station/direction-3.png"),
]
const CALL_DEVICE_ROTATIONS: Array[Texture2D] = [
	preload("res://assets/furniture/rotations/call-device/direction-0.png"),
	preload("res://assets/furniture/rotations/call-device/direction-1.png"),
	preload("res://assets/furniture/rotations/call-device/direction-2.png"),
	preload("res://assets/furniture/rotations/call-device/direction-3.png"),
]
const DINING_SET_ROTATIONS: Array[Texture2D] = [
	preload("res://assets/furniture/rotations/dining-set/direction-0.png"),
	preload("res://assets/furniture/rotations/dining-set/direction-1.png"),
	preload("res://assets/furniture/rotations/dining-set/direction-2.png"),
	preload("res://assets/furniture/rotations/dining-set/direction-3.png"),
]

const TILE_WIDTH := 90.0
const TILE_HEIGHT := 45.0
const WORLD_ORIGIN := Vector2(560.0, 250.0)
const CAFE_VIEW_RECT := Rect2(0.0, 58.0, 1120.0, 842.0)
const TICK_SECONDS := 0.05
const LAYOUT_SAVE_PATH := "user://cafe_layout.json"
const LAYOUT_VERSION := 2
const FLOOR_GRID_MIN := Vector2i(0, 0)
const FLOOR_GRID_MAX := Vector2i(16, 12)

const COLOR_BG := Color("171a18")
const COLOR_PANEL := Color("202723")
const COLOR_PANEL_ALT := Color("28322c")
const COLOR_CREAM := Color("f3e4c6")
const COLOR_HONEY := Color("c99149")
const COLOR_WOOD := Color("815432")
const COLOR_TERRA := Color("b86343")
const COLOR_GREEN := Color("4f765d")
const COLOR_TEAL := Color("52d2c4")
const COLOR_RED := Color("d96c62")
const COLOR_ORANGE := Color("e6aa56")

var simulation = SimulationCoreScript.new()
var accumulator := 0.0
var ui_refresh_accumulator := 0.0
var draft_program: Array[String] = []
var last_block_index := -1
var selected_robot := false
var furniture_items: Array[FurnitureItem] = []
var selected_furniture: FurnitureItem
var dragging_furniture: FurnitureItem
var furniture_drag_offset := Vector2.ZERO
var furniture_drag_origin := Vector2.ZERO
var furniture_placement_valid := true
var placement_message := "가구를 클릭하고 드래그해 배치할 수 있습니다."

var editor_panel: PanelContainer
var program_list: VBoxContainer
var library_select: OptionButton
var hud_label: Label
var robot_status_label: Label
var log_label: RichTextLabel
var open_editor_button: Button
var result_panel: PanelContainer
var result_label: Label

func _ready() -> void:
	_build_world_objects()
	_build_ui()
	_refresh_ui(true)
	queue_redraw()

func _process(delta: float) -> void:
	accumulator += delta
	var processed_ticks := 0
	while accumulator >= TICK_SECONDS and processed_ticks < 8:
		simulation.step(TICK_SECONDS)
		accumulator -= TICK_SECONDS
		processed_ticks += 1
	ui_refresh_accumulator += delta
	if ui_refresh_accumulator >= 0.1:
		_refresh_ui()
		ui_refresh_accumulator = 0.0
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), COLOR_BG)
	draw_texture_rect(EMPTY_CAFE_SHELL, CAFE_VIEW_RECT, false)
	draw_rect(CAFE_VIEW_RECT, Color("2f1b0e"), false, 2.0)
	_draw_runtime_path()
	_draw_cups()
	_draw_world_entities()

func _build_world_objects() -> void:
	_add_furniture("shelf-01", "컵 선반", "cup_shelf", Vector2(430, 350), Vector2i(2, 1), {"robot": Vector2(58, 20)}, 250.0, SHELF_ROTATIONS)
	_add_furniture("machine-01", "에스프레소 스테이션", "espresso_station", Vector2(625, 382), Vector2i(3, 1), {"robot": Vector2(20, 34)}, 250.0, ESPRESSO_ROTATIONS)
	_add_furniture("pos-01", "POS 카운터", "pos_counter", Vector2(765, 486), Vector2i(2, 1), {"robot": Vector2(-48, 20), "customer": Vector2(52, 40)}, 250.0, POS_ROTATIONS)
	_add_furniture("pickup-01", "픽업대", "pickup_counter", Vector2(705, 590), Vector2i(2, 1), {"robot": Vector2(-32, 24), "customer": Vector2(62, 34)}, 250.0, PICKUP_ROTATIONS)
	_add_furniture("call-01", "완성 호출기", "call_device", Vector2(845, 565), Vector2i(1, 1), {"robot": Vector2(-38, 16)}, 105.0, CALL_DEVICE_ROTATIONS)
	_add_furniture("table-01", "4인 테이블", "dining_set", Vector2(350, 650), Vector2i(2, 2), {}, 280.0, DINING_SET_ROTATIONS, DINING_SEAT_OFFSETS, Vector2(0, 10))
	_add_furniture("table-02", "4인 테이블", "dining_set", Vector2(575, 745), Vector2i(2, 2), {}, 280.0, DINING_SET_ROTATIONS, DINING_SEAT_OFFSETS, Vector2(0, 10))
	_load_layout()
	_sync_all_stations()
	_sync_all_seats()

func _add_furniture(
	item_id: String,
	display_name: String,
	texture_key: String,
	item_position: Vector2,
	footprint: Vector2i,
	interaction_offsets: Dictionary = {},
	display_size := 320.0,
	rotation_textures: Array[Texture2D] = [],
	seat_offsets: Array[Vector2] = [],
	visual_offset := Vector2.ZERO,
) -> void:
	var item: FurnitureItem = FurnitureItemScript.new().configure(
		item_id,
		display_name,
		FURNITURE_TEXTURES[texture_key],
		item_position,
		footprint,
		interaction_offsets,
		display_size,
	)
	item.set_rotation_textures(rotation_textures)
	item.set_seat_offsets(seat_offsets)
	item.set_visual_offset(visual_offset)
	add_child(item)
	furniture_items.append(item)

func _draw_furniture_world() -> void:
	var sorted_items := furniture_items.duplicate()
	sorted_items.sort_custom(func(a: FurnitureItem, b: FurnitureItem) -> bool: return a.position.y < b.position.y)
	for item: FurnitureItem in sorted_items:
		_draw_furniture_item(item)

func _draw_furniture_item(item: FurnitureItem) -> void:
	var item_rect := Rect2(
		item.position + item.visual_offset + Vector2(-item.display_size * 0.5, -item.display_size),
		Vector2(item.display_size, item.display_size),
	)
	draw_texture_rect(item.texture, item_rect, false)
	if item == selected_furniture:
		var radius_x := 40.0 + item.footprint.x * 12.0
		var radius_y := 17.0 + item.footprint.y * 6.0
		var diamond := PackedVector2Array([
			item.position + Vector2(0, -radius_y),
			item.position + Vector2(radius_x, 0),
			item.position + Vector2(0, radius_y),
			item.position + Vector2(-radius_x, 0),
			item.position + Vector2(0, -radius_y),
		])
		var placement_color := COLOR_TEAL if furniture_placement_valid else COLOR_RED
		draw_colored_polygon(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3]]), Color(placement_color, 0.16))
		draw_polyline(diamond, placement_color, 3.0)

func _draw_world_entities() -> void:
	var entities: Array[Dictionary] = []
	for item: FurnitureItem in furniture_items:
		entities.append({"kind": "furniture", "sort_y": item.position.y, "item": item})
	for index in range(simulation.state.customers.size()):
		var customer: Dictionary = simulation.state.customers[index]
		if customer.status != "done":
			var customer_sort_y: float = _iso(customer.position).y
			if customer.status == "seated":
				customer_sort_y += 80.0
			entities.append({"kind": "customer", "sort_y": customer_sort_y, "index": index})
	entities.append({"kind": "robot", "sort_y": _iso(simulation.state.robot.position).y})
	entities.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.sort_y) < float(b.sort_y))
	for entity in entities:
		match entity.kind:
			"furniture": _draw_furniture_item(entity.item)
			"customer": _draw_customer(int(entity.index))
			"robot": _draw_robot()

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	layer.add_child(root)

	var top_panel := PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_bottom = 58.0
	top_panel.add_theme_stylebox_override("panel", _panel_style(COLOR_PANEL, 0, COLOR_WOOD))
	root.add_child(top_panel)
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	top_panel.add_child(top_bar)

	var title := Label.new()
	title.text = "  HUMANOID CAFE TYCOON  ·  FIRST SHIFT"
	title.add_theme_color_override("font_color", COLOR_CREAM)
	title.add_theme_font_size_override("font_size", 19)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(title)

	hud_label = Label.new()
	hud_label.add_theme_color_override("font_color", COLOR_CREAM)
	hud_label.add_theme_font_size_override("font_size", 16)
	top_bar.add_child(hud_label)

	var pause_button := _make_button("⏯  Space")
	pause_button.pressed.connect(_toggle_pause)
	top_bar.add_child(pause_button)
	for speed in [1, 2, 3]:
		var speed_button := _make_button("%dx" % speed)
		speed_button.pressed.connect(_set_speed.bind(speed))
		top_bar.add_child(speed_button)

	open_editor_button = _make_button("프로그램 열기  E")
	open_editor_button.pressed.connect(_open_editor)
	top_bar.add_child(open_editor_button)

	var status_panel := PanelContainer.new()
	status_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	status_panel.anchor_left = 0.70
	status_panel.offset_top = 58.0
	status_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.09, 0.12, 0.1, 0.94), 12, COLOR_GREEN))
	root.add_child(status_panel)
	var status_margin := MarginContainer.new()
	status_margin.add_theme_constant_override("margin_left", 16)
	status_margin.add_theme_constant_override("margin_right", 16)
	status_margin.add_theme_constant_override("margin_top", 12)
	status_margin.add_theme_constant_override("margin_bottom", 12)
	status_panel.add_child(status_margin)
	var status_box := VBoxContainer.new()
	status_margin.add_child(status_box)
	robot_status_label = Label.new()
	robot_status_label.add_theme_color_override("font_color", COLOR_CREAM)
	robot_status_label.add_theme_font_size_override("font_size", 16)
	robot_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_box.add_child(robot_status_label)
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = true
	log_label.fit_content = false
	log_label.custom_minimum_size = Vector2(0, 120)
	log_label.add_theme_font_size_override("normal_font_size", 13)
	status_box.add_child(log_label)

	editor_panel = PanelContainer.new()
	editor_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	editor_panel.anchor_right = 0.70
	editor_panel.offset_top = -380.0
	editor_panel.add_theme_stylebox_override("panel", _panel_style(Color("18201c"), 0, COLOR_TEAL))
	root.add_child(editor_panel)
	var editor_margin := MarginContainer.new()
	editor_margin.add_theme_constant_override("margin_left", 16)
	editor_margin.add_theme_constant_override("margin_right", 16)
	editor_margin.add_theme_constant_override("margin_top", 14)
	editor_margin.add_theme_constant_override("margin_bottom", 14)
	editor_panel.add_child(editor_margin)
	var editor_box := VBoxContainer.new()
	editor_box.add_theme_constant_override("separation", 10)
	editor_margin.add_child(editor_box)

	var editor_title := Label.new()
	editor_title.text = "R-01 · 영업 프로그램"
	editor_title.add_theme_color_override("font_color", COLOR_TEAL)
	editor_title.add_theme_font_size_override("font_size", 22)
	editor_box.add_child(editor_title)
	var editor_note := Label.new()
	editor_note.text = "위에서 아래로 실행됩니다. 성공하면 다음 블록으로 이동합니다."
	editor_note.add_theme_color_override("font_color", Color("aab9af"))
	editor_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	editor_box.add_child(editor_note)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	editor_box.add_child(scroll)
	program_list = VBoxContainer.new()
	program_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	program_list.add_theme_constant_override("separation", 6)
	scroll.add_child(program_list)

	var library_label := Label.new()
	library_label.text = "블록 라이브러리"
	library_label.add_theme_color_override("font_color", COLOR_CREAM)
	editor_box.add_child(library_label)
	var library_row := HBoxContainer.new()
	editor_box.add_child(library_row)
	library_select = OptionButton.new()
	library_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for block in BlockCatalogScript.CATALOG:
		library_select.add_item("[%s] %s" % [block.group, block.label])
		library_select.set_item_metadata(library_select.item_count - 1, block.type)
	library_row.add_child(library_select)
	var add_button := _make_button("+ 추가")
	add_button.pressed.connect(_add_selected_block)
	library_row.add_child(add_button)

	var editor_actions := HBoxContainer.new()
	editor_actions.alignment = BoxContainer.ALIGNMENT_END
	editor_box.add_child(editor_actions)
	var clear_button := _make_button("모두 지우기")
	clear_button.pressed.connect(_clear_draft)
	editor_actions.add_child(clear_button)
	var close_button := _make_button("닫기")
	close_button.pressed.connect(_close_editor)
	editor_actions.add_child(close_button)
	var apply_button := _make_button("✓ 적용 후 재생")
	apply_button.add_theme_color_override("font_color", COLOR_TEAL)
	apply_button.pressed.connect(_apply_draft)
	editor_actions.add_child(apply_button)
	editor_panel.visible = false

	result_panel = PanelContainer.new()
	result_panel.set_anchors_preset(Control.PRESET_CENTER)
	result_panel.position = Vector2(-250, -160)
	result_panel.size = Vector2(500, 320)
	result_panel.add_theme_stylebox_override("panel", _panel_style(Color("1c2923"), 18, COLOR_TEAL))
	root.add_child(result_panel)
	var result_margin := MarginContainer.new()
	result_margin.add_theme_constant_override("margin_left", 28)
	result_margin.add_theme_constant_override("margin_right", 28)
	result_margin.add_theme_constant_override("margin_top", 24)
	result_margin.add_theme_constant_override("margin_bottom", 24)
	result_panel.add_child(result_margin)
	var result_box := VBoxContainer.new()
	result_box.alignment = BoxContainer.ALIGNMENT_CENTER
	result_margin.add_child(result_box)
	var result_title := Label.new()
	result_title.text = "FIRST SHIFT COMPLETE"
	result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_title.add_theme_color_override("font_color", COLOR_TEAL)
	result_title.add_theme_font_size_override("font_size", 28)
	result_box.add_child(result_title)
	result_label = Label.new()
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label.add_theme_color_override("font_color", COLOR_CREAM)
	result_label.add_theme_font_size_override("font_size", 18)
	result_box.add_child(result_label)
	var replay_button := _make_button("같은 프로그램으로 다시 실행")
	replay_button.pressed.connect(_restart_scenario)
	result_box.add_child(replay_button)
	result_panel.visible = false

func _refresh_ui(force_rebuild := false) -> void:
	var state: Dictionary = simulation.state
	var minutes := int(state.time) / 60
	var seconds := int(state.time) % 60
	hud_label.text = "시뮬레이션 %02d:%02d  ·  주문 %d/3  ·  %dx  " % [minutes, seconds, simulation.completed_orders(), state.speed]
	var runtime: Dictionary = state.runtime
	var current_label := "프로그램 없음"
	if not state.program.is_empty() and runtime.block_index < state.program.size():
		current_label = BlockCatalogScript.label_for(state.program[runtime.block_index])
	var status_text := "R-01  ·  %s\n현재 명령: %s" % [_status_korean(runtime.status), current_label]
	if runtime.failure != "":
		status_text += "\n실패 원인: %s" % runtime.failure
	elif state.program.is_empty():
		status_text += "\n손님이 오기 전에 프로그램을 만들어 주세요."
	if selected_furniture != null:
		status_text += "\n\n배치 객체: %s  ·  %dx%d칸" % [selected_furniture.display_name, selected_furniture.footprint.x, selected_furniture.footprint.y]
		status_text += "\n%s" % placement_message
	robot_status_label.text = status_text
	_refresh_log()
	if editor_panel.visible and (force_rebuild or last_block_index != runtime.block_index):
		_rebuild_program_list()
	last_block_index = runtime.block_index
	result_panel.visible = state.completed
	if state.completed:
		result_label.text = "완료 주문  3 / 3\n전체 시간  %.1f초\n행동 실패  %d회\n프로그램 버전  v%d" % [state.time, _failure_count(), state.program_version]

func _refresh_log() -> void:
	var logs: Array = simulation.state.logs
	var start := maxi(0, logs.size() - 5)
	var lines: Array[String] = []
	for index in range(start, logs.size()):
		var entry: Dictionary = logs[index]
		var color := "#72d29a"
		var marker := "✓"
		if entry.outcome == "failure":
			color = "#e87970"
			marker = "!"
		elif entry.outcome == "waiting":
			color = "#e6aa56"
			marker = "…"
		lines.append("[color=%s]%s[/color]  %s" % [color, marker, entry.message])
	log_label.text = "\n".join(lines)

func _rebuild_program_list() -> void:
	for child in program_list.get_children():
		child.queue_free()
	if draft_program.is_empty():
		var empty_label := Label.new()
		empty_label.text = "아직 블록이 없습니다.\n아래 라이브러리에서 첫 명령을 추가하세요."
		empty_label.add_theme_color_override("font_color", Color("8d9a91"))
		empty_label.custom_minimum_size = Vector2(0, 90)
		empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		program_list.add_child(empty_label)
		return
	for index in range(draft_program.size()):
		var block_type := draft_program[index]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var style := _panel_style(COLOR_PANEL_ALT, 8, COLOR_WOOD)
		if not simulation.state.program.is_empty() and index == simulation.state.runtime.block_index:
			style.border_color = COLOR_TEAL
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.add_theme_stylebox_override("panel", style)
		row.add_child(panel)
		var block_label := Label.new()
		block_label.text = "%02d   %s" % [index + 1, BlockCatalogScript.label_for(block_type)]
		block_label.add_theme_color_override("font_color", COLOR_CREAM)
		block_label.add_theme_font_size_override("font_size", 14)
		panel.add_child(block_label)
		var up := _make_button("↑")
		up.disabled = index == 0
		up.pressed.connect(_move_draft_block.bind(index, -1))
		row.add_child(up)
		var down := _make_button("↓")
		down.disabled = index == draft_program.size() - 1
		down.pressed.connect(_move_draft_block.bind(index, 1))
		row.add_child(down)
		var remove := _make_button("×")
		remove.pressed.connect(_remove_draft_block.bind(index))
		row.add_child(remove)
		program_list.add_child(row)

func _open_editor() -> void:
	draft_program = simulation.state.program.duplicate()
	simulation.state.editing = true
	simulation.state.paused = true
	editor_panel.visible = true
	open_editor_button.visible = false
	_rebuild_program_list()

func _close_editor() -> void:
	simulation.state.editing = false
	simulation.state.paused = false
	editor_panel.visible = false
	open_editor_button.visible = true

func _apply_draft() -> void:
	simulation.apply_program(draft_program)
	editor_panel.visible = false
	open_editor_button.visible = true
	last_block_index = -1

func _add_selected_block() -> void:
	var index := library_select.selected
	if index < 0:
		return
	draft_program.append(str(library_select.get_item_metadata(index)))
	_rebuild_program_list()

func _move_draft_block(index: int, direction: int) -> void:
	var target := index + direction
	if target < 0 or target >= draft_program.size():
		return
	var value := draft_program[index]
	draft_program[index] = draft_program[target]
	draft_program[target] = value
	_rebuild_program_list()

func _remove_draft_block(index: int) -> void:
	if index >= 0 and index < draft_program.size():
		draft_program.remove_at(index)
		_rebuild_program_list()

func _clear_draft() -> void:
	draft_program.clear()
	_rebuild_program_list()

func _toggle_pause() -> void:
	if simulation.state.editing:
		return
	simulation.state.paused = not simulation.state.paused

func _set_speed(speed: int) -> void:
	simulation.state.speed = speed

func _restart_scenario() -> void:
	var program: Array[String] = []
	for block_type in simulation.state.program:
		program.append(block_type)
	simulation.reset(program)
	_sync_all_stations()
	_sync_all_seats()
	result_panel.visible = false
	last_block_index = -1

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE: _toggle_pause()
			KEY_E:
				if editor_panel.visible:
					_close_editor()
				else:
					_open_editor()
			KEY_1: _set_speed(1)
			KEY_2: _set_speed(2)
			KEY_3: _set_speed(3)
			KEY_R: _rotate_selected_furniture()
	elif event is InputEventMouseMotion and dragging_furniture != null:
		dragging_furniture.position = _snap_furniture_point(event.position - furniture_drag_offset)
		furniture_placement_valid = _can_place_furniture(dragging_furniture)
		placement_message = "배치 가능 · 놓으면 자동 저장" if furniture_placement_valid else "배치 불가 · 다른 가구 또는 방 경계와 겹칩니다."
		_refresh_ui()
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			if dragging_furniture != null:
				if furniture_placement_valid:
					_sync_furniture_station(dragging_furniture)
					if dragging_furniture.item_id.begins_with("table-"):
						_sync_all_seats()
					_save_layout()
					placement_message = "배치 저장됨 · 다시 드래그해 이동"
				else:
					dragging_furniture.position = furniture_drag_origin
					placement_message = "겹치는 배치를 취소하고 이전 위치로 되돌렸습니다."
			dragging_furniture = null
			furniture_placement_valid = true
			_refresh_ui()
			queue_redraw()
			return
		var viewport_size := get_viewport_rect().size
		if editor_panel.visible and event.position.x < viewport_size.x * 0.70 and event.position.y > viewport_size.y - 380.0:
			return
		if not CAFE_VIEW_RECT.has_point(event.position):
			return
		var robot_screen := _iso(simulation.state.robot.position)
		if event.position.distance_to(robot_screen) < 42.0:
			selected_robot = true
			_open_editor()
			return
		var hit := _furniture_at(event.position)
		if hit != null:
			selected_furniture = hit
			selected_robot = false
			dragging_furniture = hit
			furniture_drag_offset = event.position - hit.position
			furniture_drag_origin = hit.position
			furniture_placement_valid = true
			placement_message = "드래그 중 · 청록색은 배치 가능, 빨간색은 배치 불가"
			if hit.can_rotate():
				placement_message += " · R키로 90° 회전"
			_refresh_ui()
			queue_redraw()
			return
		selected_furniture = null
		_refresh_ui()
		queue_redraw()

func _furniture_at(screen_point: Vector2) -> FurnitureItem:
	var sorted_items := furniture_items.duplicate()
	sorted_items.sort_custom(func(a: FurnitureItem, b: FurnitureItem) -> bool: return a.position.y > b.position.y)
	for item: FurnitureItem in sorted_items:
		if item.contains_screen_point(screen_point):
			return item
	return null

func _rotate_selected_furniture() -> void:
	if selected_furniture == null or dragging_furniture != null:
		return
	if not selected_furniture.can_rotate():
		placement_message = "이 가구는 방향별 스프라이트를 준비 중입니다."
		_refresh_ui()
		return
	var previous_rotation := selected_furniture.rotation_index
	selected_furniture.rotate_clockwise()
	if _can_place_furniture(selected_furniture):
		_sync_furniture_station(selected_furniture)
		if selected_furniture.item_id.begins_with("table-"):
			_sync_all_seats()
		_save_layout()
		placement_message = "오른쪽으로 90° 회전하고 저장했습니다."
	else:
		selected_furniture.set_rotation_index(previous_rotation)
		placement_message = "회전할 공간이 없어 이전 방향으로 되돌렸습니다."
	_refresh_ui()
	queue_redraw()

func _snap_furniture_point(screen_point: Vector2) -> Vector2:
	var grid := _screen_to_grid(screen_point)
	return _iso(Vector2(roundi(grid.x), roundi(grid.y)))

func _furniture_grid_origin(item: FurnitureItem) -> Vector2i:
	var grid := _screen_to_grid(item.position)
	return Vector2i(roundi(grid.x), roundi(grid.y))

func _can_place_furniture(item: FurnitureItem) -> bool:
	var own_grid := _furniture_grid_origin(item)
	if own_grid.x < FLOOR_GRID_MIN.x or own_grid.y < FLOOR_GRID_MIN.y:
		return false
	if own_grid.x + item.footprint.x - 1 > FLOOR_GRID_MAX.x:
		return false
	if own_grid.y + item.footprint.y - 1 > FLOOR_GRID_MAX.y:
		return false
	if not CAFE_VIEW_RECT.has_point(item.position):
		return false
	for other: FurnitureItem in furniture_items:
		if other == item:
			continue
		if item.overlaps_at(other, own_grid, _furniture_grid_origin(other)):
			return false
	return true

func _save_layout() -> void:
	var items: Array[Dictionary] = []
	for item: FurnitureItem in furniture_items:
		items.append({
			"id": item.item_id,
			"x": item.position.x,
			"y": item.position.y,
			"rotation": item.rotation_index,
		})
	var file := FileAccess.open(LAYOUT_SAVE_PATH, FileAccess.WRITE)
	if file == null:
		placement_message = "배치는 적용됐지만 저장 파일을 열 수 없습니다."
		return
	file.store_string(JSON.stringify({"version": LAYOUT_VERSION, "items": items}, "\t"))

func _load_layout() -> void:
	if not FileAccess.file_exists(LAYOUT_SAVE_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_SAVE_PATH))
	if not parsed is Dictionary or not parsed.has("items"):
		return
	if int(parsed.get("version", 0)) != LAYOUT_VERSION:
		return
	for entry in parsed.items:
		if not entry is Dictionary or not entry.has("id"):
			continue
		for item: FurnitureItem in furniture_items:
			if item.item_id == str(entry.id):
				item.position = Vector2(float(entry.get("x", item.position.x)), float(entry.get("y", item.position.y)))
				item.set_rotation_index(int(entry.get("rotation", 0)))
				break

func _sync_all_stations() -> void:
	for item: FurnitureItem in furniture_items:
		_sync_furniture_station(item)

func _sync_furniture_station(item: FurnitureItem) -> void:
	var station_id := ""
	match item.item_id:
		"shelf-01": station_id = "shelf"
		"machine-01": station_id = "machine"
		"pos-01": station_id = "pos"
		"pickup-01": station_id = "pickup"
	if station_id == "":
		return
	var object_grid := _screen_to_grid(item.position)
	var robot_grid := _screen_to_grid(item.interaction_point("robot"))
	simulation.set_station(station_id, object_grid, robot_grid)

func _sync_all_seats() -> void:
	var seat_positions: Array[Vector2] = []
	for item: FurnitureItem in furniture_items:
		for seat_point in item.seat_points():
			seat_positions.append(_screen_to_grid(seat_point))
	simulation.set_seats(seat_positions)

func _screen_to_grid(screen_position: Vector2) -> Vector2:
	var delta := screen_position - WORLD_ORIGIN
	var diagonal_x := delta.x / (TILE_WIDTH * 0.5)
	var diagonal_y := delta.y / (TILE_HEIGHT * 0.5)
	return Vector2(
		(diagonal_y + diagonal_x) * 0.5,
		(diagonal_y - diagonal_x) * 0.5,
	)

func _draw_floor() -> void:
	for y in range(10):
		for x in range(12):
			var center := _iso(Vector2(x, y))
			var points := PackedVector2Array([
				center + Vector2(0, -TILE_HEIGHT * 0.5),
				center + Vector2(TILE_WIDTH * 0.5, 0),
				center + Vector2(0, TILE_HEIGHT * 0.5),
				center + Vector2(-TILE_WIDTH * 0.5, 0),
			])
			var color := Color("44392c") if y < 6 else Color("574834")
			if (x + y) % 2 == 0:
				color = color.lightened(0.035)
			draw_colored_polygon(points, color)
			draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[3], points[0]]), Color(0.75, 0.61, 0.42, 0.17), 1.0)

func _draw_counter() -> void:
	var left := _iso(Vector2(3.5, 5.0))
	var right := _iso(Vector2(10.0, 5.0))
	draw_line(left + Vector2(0, -20), right + Vector2(0, -20), COLOR_WOOD, 22.0)

func _draw_fixture(grid: Vector2, color: Color, label: String) -> void:
	var position := _iso(grid)
	draw_rect(Rect2(position + Vector2(-31, -42), Vector2(62, 42)), color, true)
	draw_rect(Rect2(position + Vector2(-31, -42), Vector2(62, 42)), COLOR_CREAM.darkened(0.5), false, 2.0)
	draw_string(ThemeDB.fallback_font, position + Vector2(-34, -50), label, HORIZONTAL_ALIGNMENT_CENTER, 68, 13, COLOR_CREAM)

func _draw_marker(grid: Vector2, color: Color, label: String) -> void:
	var position := _iso(grid)
	draw_circle(position, 14.0, Color(color, 0.18))
	draw_arc(position, 14.0, 0, TAU, 28, color, 2.0)
	draw_string(ThemeDB.fallback_font, position + Vector2(-22, 27), label, HORIZONTAL_ALIGNMENT_CENTER, 44, 12, color)

func _draw_robot() -> void:
	var robot: Dictionary = simulation.state.robot
	var position := _iso(robot.position)
	draw_circle(position + Vector2(0, 2), 23.0, Color(0, 0, 0, 0.28))
	draw_arc(position, 28.0, 0, TAU, 32, COLOR_TEAL if selected_robot else Color(0.4, 0.5, 0.45, 0.5), 2.0)
	var runtime: Dictionary = simulation.state.runtime
	var frame := int(simulation.state.time * 8.0) % 4 if runtime.has_target else 0
	var source_rect := Rect2(frame * 384.0, 0.0, 384.0, 384.0)
	var robot_rect := Rect2(position + Vector2(-49.0, -96.0), Vector2(98.0, 98.0))
	draw_texture_rect_region(R01_WALK_SE, robot_rect, source_rect)
	draw_string(ThemeDB.fallback_font, position + Vector2(-28, -104), "R-01", HORIZONTAL_ALIGNMENT_CENTER, 56, 14, COLOR_TEAL)
	if robot.holding_cup_id != "":
		draw_rect(Rect2(position + Vector2(18, -31), Vector2(10, 14)), COLOR_CREAM, true)

func _draw_customers() -> void:
	for index in range(simulation.state.customers.size()):
		var customer: Dictionary = simulation.state.customers[index]
		if customer.status == "done":
			continue
		var position := _iso(customer.position)
		draw_ellipse_shadow(position + Vector2(0.0, 1.0), Vector2(22.0, 8.0))
		var moving: bool = customer.status in ["entering", "waiting_pickup", "called", "leaving"]
		var frame := int((simulation.state.time + index * 0.13) * 7.0) % 4 if moving else 0
		var source_rect := Rect2(frame * 384.0, 0.0, 384.0, 384.0)
		var customer_rect := Rect2(position + Vector2(-43.0, -85.0), Vector2(86.0, 86.0))
		draw_texture_rect_region(CUSTOMER_01_WALK_NW, customer_rect, source_rect)
		draw_string(ThemeDB.fallback_font, position + Vector2(-30, -49), customer.name, HORIZONTAL_ALIGNMENT_CENTER, 60, 13, COLOR_CREAM)
		if customer.status == "waiting_order":
			draw_string(ThemeDB.fallback_font, position + Vector2(-38, 37), "주문 대기", HORIZONTAL_ALIGNMENT_CENTER, 76, 12, COLOR_ORANGE)
		elif customer.status == "called":
			draw_string(ThemeDB.fallback_font, position + Vector2(-38, 37), "픽업!", HORIZONTAL_ALIGNMENT_CENTER, 76, 12, COLOR_TEAL)

func _draw_customer(index: int) -> void:
	var customer: Dictionary = simulation.state.customers[index]
	if customer.status == "done":
		return
	var position := _iso(customer.position)
	var is_seated: bool = customer.status == "seated"
	if not is_seated:
		draw_ellipse_shadow(position + Vector2(0.0, 1.0), Vector2(25.0, 9.0))
	var moving: bool = customer.status in ["entering", "waiting_pickup", "called", "to_seat", "leaving"]
	var frame := int((simulation.state.time + index * 0.13) * (2.0 if is_seated else 7.0)) % 4 if moving or is_seated else 0
	var source_rect := Rect2(frame * 384.0, 0.0, 384.0, 384.0)
	var customer_rect := Rect2(position + Vector2(-61.0, -121.0), Vector2(122.0, 122.0))
	draw_texture_rect_region(CUSTOMER_01_SEATED if is_seated else CUSTOMER_01_WALK_NW, customer_rect, source_rect)
	draw_string(ThemeDB.fallback_font, position + Vector2(-35, -128), customer.name, HORIZONTAL_ALIGNMENT_CENTER, 70, 13, COLOR_CREAM)
	if customer.status == "waiting_order":
		draw_string(ThemeDB.fallback_font, position + Vector2(-40, 38), "주문 대기", HORIZONTAL_ALIGNMENT_CENTER, 80, 12, COLOR_ORANGE)
	elif customer.status == "called":
		draw_string(ThemeDB.fallback_font, position + Vector2(-40, 38), "픽업!", HORIZONTAL_ALIGNMENT_CENTER, 80, 12, COLOR_TEAL)

func draw_ellipse_shadow(position: Vector2, radius: Vector2) -> void:
	var points := PackedVector2Array()
	for step in range(24):
		var angle := TAU * float(step) / 24.0
		points.append(position + Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	draw_colored_polygon(points, Color(0.0, 0.0, 0.0, 0.28))

func _draw_cups() -> void:
	for cup in simulation.state.cups:
		if cup.status in ["served", "held"]:
			continue
		var position := _iso(cup.position)
		var color := COLOR_CREAM if cup.status in ["shelf", "machine"] else COLOR_HONEY
		draw_rect(Rect2(position + Vector2(-5, -14), Vector2(10, 13)), color, true)

func _draw_runtime_path() -> void:
	var runtime: Dictionary = simulation.state.runtime
	if not runtime.has_target:
		return
	var from := _iso(simulation.state.robot.position)
	var to := _iso(runtime.target)
	draw_dashed_line(from, to, COLOR_TEAL, 2.0, 8.0)

func _iso(grid: Vector2) -> Vector2:
	return WORLD_ORIGIN + Vector2(
		(grid.x - grid.y) * TILE_WIDTH * 0.5,
		(grid.x + grid.y) * TILE_HEIGHT * 0.5
	)

func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 14)
	return button

func _panel_style(color: Color, radius: int, border_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(border_color, 0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func _status_korean(status: String) -> String:
	match status:
		"running": return "실행 중"
		"failed": return "실패로 정지"
		"complete": return "완료"
		_: return "대기 중"

func _failure_count() -> int:
	var count := 0
	for entry in simulation.state.logs:
		if entry.outcome == "failure":
			count += 1
	return count
