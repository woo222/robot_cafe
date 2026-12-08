extends SceneTree

const SimulationCoreScript = preload("res://scripts/simulation/simulation_core.gd")
const BlockCatalogScript = preload("res://scripts/simulation/block_catalog.gd")
const FurnitureItemScript = preload("res://scripts/world/furniture_item.gd")

var failures := 0

func _init() -> void:
	_test_canonical_program_serves_three_customers()
	_test_missing_pos_move_fails_clearly()
	_test_moved_stations_drive_the_program()
	_test_customers_use_available_seats()
	_test_furniture_footprint_overlap()
	if failures == 0:
		print("PASS: 5 prototype simulation tests")
		quit(0)
	else:
		push_error("FAIL: %d prototype simulation test(s)" % failures)
		quit(1)

func _test_canonical_program_serves_three_customers() -> void:
	var simulation = SimulationCoreScript.new(BlockCatalogScript.canonical_program())
	if simulation == null:
		failures += 1
		push_error("  ✗ simulation could not be created")
		return
	for tick in range(3000):
		simulation.step(0.05)
		if simulation.state.completed:
			break
	_expect(simulation.state.completed, "canonical program completes the scenario")
	_expect(simulation.completed_orders() == 3, "canonical program completes three orders")

func _test_missing_pos_move_fails_clearly() -> void:
	var program: Array[String] = []
	for block_type in BlockCatalogScript.canonical_program():
		if block_type != "move_pos":
			program.append(block_type)
	var simulation = SimulationCoreScript.new(program)
	if simulation == null:
		failures += 1
		push_error("  ✗ simulation could not be created")
		return
	for tick in range(800):
		simulation.step(0.05)
		if simulation.state.runtime.status == "failed":
			break
	_expect(simulation.state.runtime.status == "failed", "missing POS movement stops execution")
	_expect("POS 조작 위치" in simulation.state.runtime.failure, "failure explains the missing POS position")

func _test_moved_stations_drive_the_program() -> void:
	var simulation = SimulationCoreScript.new(BlockCatalogScript.canonical_program())
	simulation.set_station("shelf", Vector2(2.0, 7.0), Vector2(3.0, 7.0))
	simulation.set_station("machine", Vector2(7.0, 2.0), Vector2(7.0, 3.0))
	simulation.set_station("pos", Vector2(9.0, 5.0), Vector2(8.0, 5.0))
	simulation.set_station("pickup", Vector2(11.0, 7.0), Vector2(10.0, 7.0))
	for tick in range(4000):
		simulation.step(0.05)
		if simulation.state.completed:
			break
	_expect(simulation.state.completed, "program follows moved furniture interaction points")
	_expect(simulation.completed_orders() == 3, "moved furniture still serves all three customers")

func _test_furniture_footprint_overlap() -> void:
	var first = FurnitureItemScript.new().configure("a", "A", null, Vector2.ZERO, Vector2i(2, 1), {"robot": Vector2(-10, 5)})
	var second = FurnitureItemScript.new().configure("b", "B", null, Vector2.ZERO, Vector2i(2, 1))
	_expect(first.overlaps_at(second, Vector2i(2, 2), Vector2i(3, 2)), "overlapping furniture cells are rejected")
	_expect(not first.overlaps_at(second, Vector2i(2, 2), Vector2i(4, 2)), "separate furniture cells remain placeable")
	var rotation_textures: Array[Texture2D] = [null, null, null, null]
	first.set_rotation_textures(rotation_textures)
	first.rotate_clockwise()
	_expect(first.footprint == Vector2i(1, 2), "90-degree rotation swaps furniture footprint axes")
	_expect(first.interaction_point("robot") == Vector2(-10, -5), "rotation moves the robot interaction side")
	first.free()
	second.free()

func _test_customers_use_available_seats() -> void:
	var simulation = SimulationCoreScript.new(BlockCatalogScript.canonical_program())
	simulation.set_seats([
		Vector2(3.0, 7.0),
		Vector2(5.0, 7.0),
		Vector2(7.0, 7.0),
	])
	var saw_seated_customer := false
	for tick in range(5000):
		simulation.step(0.05)
		for customer in simulation.state.customers:
			if customer.status == "seated":
				saw_seated_customer = true
		if simulation.state.completed:
			break
	_expect(saw_seated_customer, "served customers walk to an available chair and sit")
	_expect(simulation.state.completed, "scenario completes after seated customers finish and leave")
	var all_seats_empty := true
	for seat in simulation.state.seats:
		if seat.occupied_by != "":
			all_seats_empty = false
	_expect(all_seats_empty, "chairs are released when customers leave")

func _expect(condition: bool, message: String) -> void:
	if condition:
		print("  ✓ %s" % message)
	else:
		failures += 1
		push_error("  ✗ %s" % message)
