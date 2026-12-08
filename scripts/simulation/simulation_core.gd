class_name SimulationCore
extends RefCounted

const BlockCatalogScript = preload("res://scripts/simulation/block_catalog.gd")

const POS := Vector2(6.5, 2.0)
const POS_ROBOT := Vector2(6.5, 3.0)
const QUEUE := Vector2(8.0, 4.0)
const MACHINE := Vector2(3.5, 1.0)
const MACHINE_ROBOT := Vector2(3.5, 2.0)
const SHELF := Vector2(1.0, 4.0)
const SHELF_ROBOT := Vector2(2.0, 4.0)
const PICKUP := Vector2(9.0, 5.0)
const PICKUP_ROBOT := Vector2(8.0, 5.0)
const PICKUP_WAIT := Vector2(10.0, 6.0)
const ENTRANCE := Vector2(14.5, 8.0)

var state: Dictionary = {}

func _init(program: Array[String] = []) -> void:
	reset(program)

func reset(program: Array[String] = []) -> void:
	state = {
		"time": 0.0,
		"paused": false,
		"editing": false,
		"speed": 1,
		"completed": false,
		"robot": {
			"position": Vector2(6.0, 6.0),
			"direction": "south",
			"holding_cup_id": "",
		},
		"customers": [],
		"seats": [],
		"orders": [],
		"stations": {
			"pos": POS,
			"pos_robot": POS_ROBOT,
			"queue": QUEUE,
			"machine": MACHINE,
			"machine_robot": MACHINE_ROBOT,
			"shelf": SHELF,
			"shelf_robot": SHELF_ROBOT,
			"pickup": PICKUP,
			"pickup_robot": PICKUP_ROBOT,
			"pickup_wait": PICKUP_WAIT,
		},
		"cups": [
			_make_cup("cup:001", SHELF),
			_make_cup("cup:002", SHELF + Vector2(0.25, 0.0)),
			_make_cup("cup:003", SHELF + Vector2(0.5, 0.0)),
		],
		"machine": {
			"position": MACHINE,
			"cup_id": "",
			"brewing_until": -1.0,
		},
		"program": program.duplicate(),
		"draft_program": program.duplicate(),
		"program_version": 1,
		"runtime": _new_runtime(program),
		"logs": [],
		"next_log_id": 1,
		"spawned": 0,
		"next_customer_at": 15.0,
		"customer_two_spawned_at": -1.0,
	}

func set_station(station_id: String, object_position: Vector2, robot_position: Vector2) -> void:
	match station_id:
		"pos":
			state.stations.pos = object_position
			state.stations.pos_robot = robot_position
			state.stations.queue = object_position + Vector2(1.0, 1.0)
		"machine":
			state.stations.machine = object_position
			state.stations.machine_robot = robot_position
			state.machine.position = object_position
		"shelf":
			state.stations.shelf = object_position
			state.stations.shelf_robot = robot_position
			for cup in state.cups:
				if cup.status == "shelf":
					cup.position = object_position
		"pickup":
			state.stations.pickup = object_position
			state.stations.pickup_robot = robot_position
			state.stations.pickup_wait = object_position + Vector2(1.0, 1.0)

func set_seats(positions: Array[Vector2]) -> void:
	var seats: Array[Dictionary] = []
	for index in range(positions.size()):
		seats.append({
			"id": "seat:%02d" % index,
			"position": positions[index],
			"occupied_by": "",
		})
	state.seats = seats
	for customer in state.customers:
		if customer.get("seat_id", "") == "":
			continue
		var seat := _find_by_id(state.seats, customer.seat_id)
		if seat.is_empty():
			customer.seat_id = ""
			customer.status = "leaving"
		else:
			seat.occupied_by = customer.id
			if customer.status == "seated":
				customer.position = seat.position

func _station(key: String) -> Vector2:
	return Vector2(state.stations[key])

func _make_cup(id: String, position: Vector2) -> Dictionary:
	return {
		"id": id,
		"position": position,
		"status": "shelf",
		"order_id": "",
	}

func _new_runtime(program: Array[String]) -> Dictionary:
	return {
		"status": "running" if not program.is_empty() else "idle",
		"block_index": 0,
		"wait_remaining": 0.0,
		"target": Vector2.ZERO,
		"has_target": false,
		"registers": {
			"customer_id": "",
			"order_id": "",
			"cup_id": "",
		},
		"failure": "",
	}

func apply_program(program: Array[String]) -> void:
	state.program = program.duplicate()
	state.draft_program = program.duplicate()
	state.program_version += 1
	state.editing = false
	state.paused = false
	state.runtime = _new_runtime(program)

func step(delta: float) -> void:
	if state.paused or state.editing or state.completed:
		return
	var scaled_delta: float = delta * float(state.speed)
	state.time += scaled_delta
	_update_machine()
	_update_scenario(scaled_delta)
	if state.runtime.status != "failed":
		_execute_current_block(scaled_delta)

func completed_orders() -> int:
	var count := 0
	for order in state.orders:
		if order.status == "complete":
			count += 1
	return count

func _update_machine() -> void:
	if state.machine.cup_id == "" or state.machine.brewing_until < 0.0:
		return
	if state.time < state.machine.brewing_until:
		return
	var cup := _find_by_id(state.cups, state.machine.cup_id)
	if not cup.is_empty() and cup.status == "brewing":
		cup.status = "drink"

func _update_scenario(delta: float) -> void:
	if state.spawned < 3 and state.time >= state.next_customer_at:
		_spawn_customer()

	if state.spawned == 1:
		var first_order := _find_order_for_customer("customer:001")
		if not first_order.is_empty():
			state.next_customer_at = first_order.created_at + 8.0
	elif state.spawned == 2 and state.customer_two_spawned_at >= 0.0:
		state.next_customer_at = state.customer_two_spawned_at + 5.0

	var queue_customers: Array = []
	for customer in state.customers:
		if customer.status in ["entering", "waiting_order"]:
			queue_customers.append(customer)

	for index in range(queue_customers.size()):
		var customer: Dictionary = queue_customers[index]
		var target := _station("queue") + Vector2(0.0, float(index) * 0.7)
		customer.position = _move_toward(customer.position, target, delta * 1.35)
		if _same_point(customer.position, target):
			customer.status = "waiting_order"

	for customer in state.customers:
		match customer.status:
			"waiting_pickup":
				customer.position = _move_toward(customer.position, _station("pickup_wait"), delta * 1.35)
			"called":
				var pickup_target := _station("pickup") + Vector2(0.0, 1.0)
				customer.position = _move_toward(customer.position, pickup_target, delta * 1.35)
				if _same_point(customer.position, pickup_target):
					_complete_pickup(customer)
			"to_seat":
				var seat := _find_by_id(state.seats, customer.seat_id)
				if seat.is_empty():
					customer.status = "leaving"
				else:
					customer.position = _move_toward(customer.position, seat.position, delta * 1.35)
					if _same_point(customer.position, seat.position):
						customer.status = "seated"
						customer.seated_until = state.time + 6.0
			"seated":
				if state.time >= float(customer.seated_until):
					_release_seat(customer)
					customer.status = "leaving"
			"leaving":
				customer.position = _move_toward(customer.position, ENTRANCE, delta * 1.5)
				if _same_point(customer.position, ENTRANCE):
					customer.status = "done"

	var all_customers_done: bool = int(state.spawned) == 3
	for customer in state.customers:
		if customer.status != "done":
			all_customers_done = false
			break
	state.completed = completed_orders() == 3 and all_customers_done

func _spawn_customer() -> void:
	var index: int = state.spawned + 1
	var names := ["민준", "서윤", "도윤"]
	state.customers.append({
		"id": "customer:%03d" % index,
		"name": names[index - 1],
		"position": ENTRANCE,
		"status": "entering",
		"order_id": "",
		"seat_id": "",
		"seated_until": -1.0,
	})
	state.spawned = index
	state.next_customer_at = INF
	if index == 2:
		state.customer_two_spawned_at = state.time

func _complete_pickup(customer: Dictionary) -> void:
	var order := _find_by_id(state.orders, customer.order_id)
	if order.is_empty():
		return
	for cup in state.cups:
		if cup.order_id == order.id and cup.status == "pickup":
			cup.status = "served"
			order.status = "complete"
			if not _assign_seat(customer):
				customer.status = "leaving"
			return

func _assign_seat(customer: Dictionary) -> bool:
	for seat in state.seats:
		if seat.occupied_by == "":
			seat.occupied_by = customer.id
			customer.seat_id = seat.id
			customer.status = "to_seat"
			return true
	return false

func _release_seat(customer: Dictionary) -> void:
	var seat := _find_by_id(state.seats, customer.get("seat_id", ""))
	if not seat.is_empty() and seat.occupied_by == customer.id:
		seat.occupied_by = ""
	customer.seat_id = ""

func _execute_current_block(delta: float) -> void:
	var program: Array = state.program
	if program.is_empty():
		state.runtime.status = "idle"
		return
	var index: int = state.runtime.block_index
	if index < 0 or index >= program.size():
		state.runtime.block_index = 0
		return
	var block_type: String = program[index]
	state.runtime.status = "running"
	state.runtime.failure = ""

	if block_type in ["move_pos", "move_cup", "move_machine", "move_pickup"]:
		_execute_move(block_type, delta)
		return

	match block_type:
		"find_customer":
			var customer := _find_first_with_status(state.customers, "waiting_order")
			if customer.is_empty():
				_idle(block_type, "주문을 기다리는 손님이 없습니다.")
			else:
				state.runtime.registers.customer_id = customer.id
				_succeed(block_type, "%s 발견" % customer.name)
		"find_pos":
			_succeed(block_type, "POS 발견")
		"face_customer":
			var customer := _find_by_id(state.customers, state.runtime.registers.customer_id)
			if customer.is_empty():
				_fail(block_type, "바라볼 손님이 유효하지 않습니다.")
			else:
				state.robot.direction = _direction_toward(state.robot.position, customer.position)
				_succeed(block_type, "%s 방향 정렬" % customer.name)
		"take_order":
			_take_order(block_type)
		"find_order":
			var order := _find_first_with_status(state.orders, "waiting")
			if order.is_empty():
				_idle(block_type, "제조를 기다리는 주문이 없습니다.")
			else:
				state.runtime.registers.order_id = order.id
				_succeed(block_type, "%s 선택" % order.id)
		"start_order":
			var order := _find_by_id(state.orders, state.runtime.registers.order_id)
			if order.is_empty() or order.status != "waiting":
				_fail(block_type, "선택한 주문을 제조할 수 없습니다.")
			else:
				order.status = "working"
				_succeed(block_type, "%s 제조 시작" % order.id)
		"find_cup":
			var cup := _find_first_with_status(state.cups, "shelf")
			if cup.is_empty():
				_fail(block_type, "컵 선반에 빈 컵이 없습니다.")
			else:
				state.runtime.registers.cup_id = cup.id
				_succeed(block_type, "%s 선택" % cup.id)
		"pick_cup":
			_pick_cup(block_type)
		"find_machine":
			_succeed(block_type, "커피 머신 발견")
		"place_machine":
			_place_machine(block_type)
		"press_brew":
			_press_brew(block_type)
		"wait_brew":
			_wait_brew(block_type, delta)
		"find_drink":
			_find_drink(block_type)
		"pick_drink":
			_pick_drink(block_type)
		"find_pickup":
			_succeed(block_type, "픽업대 발견")
		"place_pickup":
			_place_pickup(block_type)
		"call_order":
			_call_order(block_type)
		_:
			_fail(block_type, "알 수 없는 명령입니다.")

func _execute_move(block_type: String, delta: float) -> void:
	var target := Vector2.ZERO
	match block_type:
		"move_pos": target = _station("pos_robot")
		"move_cup": target = _station("shelf_robot")
		"move_machine": target = _station("machine_robot")
		"move_pickup": target = _station("pickup_robot")
	state.runtime.target = target
	state.runtime.has_target = true
	state.robot.direction = _direction_toward(state.robot.position, target)
	state.robot.position = _move_toward(state.robot.position, target, delta * 2.2)
	if _same_point(state.robot.position, target):
		_succeed(block_type, "%s 도착" % BlockCatalogScript.label_for(block_type))

func _take_order(block_type: String) -> void:
	var customer := _find_by_id(state.customers, state.runtime.registers.customer_id)
	if customer.is_empty():
		_fail(block_type, "주문을 받을 손님이 선택되지 않았습니다.")
		return
	if not _same_point(state.robot.position, _station("pos_robot"), 0.2):
		_fail(block_type, "R-01이 POS 조작 위치에 없습니다.")
		return
	if customer.status != "waiting_order":
		_fail(block_type, "손님이 주문 대기 상태가 아닙니다.")
		return
	var expected := _direction_toward(state.robot.position, customer.position)
	if state.robot.direction != expected:
		_fail(block_type, "R-01이 손님을 바라보고 있지 않습니다.")
		return
	var order_id := "order:%03d" % (state.orders.size() + 1)
	state.orders.append({
		"id": order_id,
		"customer_id": customer.id,
		"status": "waiting",
		"created_at": state.time,
	})
	customer.order_id = order_id
	customer.status = "waiting_pickup"
	state.runtime.registers.order_id = order_id
	_succeed(block_type, "%s 주문 생성" % order_id)

func _pick_cup(block_type: String) -> void:
	if state.robot.holding_cup_id != "":
		_fail(block_type, "R-01의 손이 이미 차 있습니다.")
		return
	var cup := _find_by_id(state.cups, state.runtime.registers.cup_id)
	if cup.is_empty() or cup.status != "shelf":
		_fail(block_type, "선택한 컵을 집을 수 없습니다.")
		return
	if not _same_point(state.robot.position, _station("shelf_robot"), 0.2):
		_fail(block_type, "컵이 도달 범위 밖에 있습니다.")
		return
	cup.status = "held"
	cup.position = state.robot.position
	cup.order_id = state.runtime.registers.order_id
	state.robot.holding_cup_id = cup.id
	_succeed(block_type, "%s 집기 성공" % cup.id)

func _place_machine(block_type: String) -> void:
	var cup := _find_by_id(state.cups, state.robot.holding_cup_id)
	if cup.is_empty():
		_fail(block_type, "R-01의 손이 비어 있습니다.")
		return
	if not _same_point(state.robot.position, _station("machine_robot"), 0.2):
		_fail(block_type, "머신 슬롯이 도달 범위 밖에 있습니다.")
		return
	if state.machine.cup_id != "":
		_fail(block_type, "머신 슬롯이 이미 차 있습니다.")
		return
	cup.status = "machine"
	cup.position = _station("machine")
	state.machine.cup_id = cup.id
	state.robot.holding_cup_id = ""
	_succeed(block_type, "컵을 머신 슬롯에 놓았습니다.")

func _press_brew(block_type: String) -> void:
	if not _same_point(state.robot.position, _station("machine_robot"), 0.2):
		_fail(block_type, "추출 버튼이 도달 범위 밖에 있습니다.")
		return
	var cup := _find_by_id(state.cups, state.machine.cup_id)
	if cup.is_empty():
		_fail(block_type, "머신 슬롯에 컵이 없습니다.")
		return
	if state.machine.brewing_until > state.time:
		_fail(block_type, "커피 머신이 이미 추출 중입니다.")
		return
	cup.status = "brewing"
	state.machine.brewing_until = state.time + 3.0
	_succeed(block_type, "아메리카노 추출 시작")

func _wait_brew(block_type: String, delta: float) -> void:
	if is_zero_approx(state.runtime.wait_remaining):
		state.runtime.wait_remaining = 3.0
	state.runtime.wait_remaining = maxf(0.0, state.runtime.wait_remaining - delta)
	if is_zero_approx(state.runtime.wait_remaining):
		_succeed(block_type, "3초 대기 완료")

func _find_drink(block_type: String) -> void:
	for cup in state.cups:
		if cup.order_id == state.runtime.registers.order_id and cup.status == "drink":
			state.runtime.registers.cup_id = cup.id
			_succeed(block_type, "%s 완성 음료 발견" % cup.id)
			return
	_fail(block_type, "작업 주문의 완성 음료가 없습니다.")

func _pick_drink(block_type: String) -> void:
	var cup := _find_by_id(state.cups, state.runtime.registers.cup_id)
	if cup.is_empty() or cup.status != "drink":
		_fail(block_type, "완성 음료를 집을 수 없습니다.")
		return
	if not _same_point(state.robot.position, _station("machine_robot"), 0.2):
		_fail(block_type, "완성 음료가 도달 범위 밖에 있습니다.")
		return
	cup.status = "held"
	cup.position = state.robot.position
	state.robot.holding_cup_id = cup.id
	state.machine.cup_id = ""
	state.machine.brewing_until = -1.0
	_succeed(block_type, "완성 음료 집기 성공")

func _place_pickup(block_type: String) -> void:
	var cup := _find_by_id(state.cups, state.robot.holding_cup_id)
	if cup.is_empty():
		_fail(block_type, "R-01의 손이 비어 있습니다.")
		return
	if not _same_point(state.robot.position, _station("pickup_robot"), 0.2):
		_fail(block_type, "픽업대가 도달 범위 밖에 있습니다.")
		return
	cup.status = "pickup"
	cup.position = _station("pickup")
	state.robot.holding_cup_id = ""
	var order := _find_by_id(state.orders, cup.order_id)
	if not order.is_empty():
		order.status = "ready"
	_succeed(block_type, "음료를 픽업대에 놓았습니다.")

func _call_order(block_type: String) -> void:
	var order := _find_by_id(state.orders, state.runtime.registers.order_id)
	if order.is_empty():
		_fail(block_type, "호출할 작업 주문이 없습니다.")
		return
	var cup := {}
	for candidate in state.cups:
		if candidate.order_id == order.id and candidate.status == "pickup":
			cup = candidate
			break
	var customer := _find_by_id(state.customers, order.customer_id)
	if cup.is_empty() or customer.is_empty():
		_fail(block_type, "호출할 완성 주문이 없습니다.")
		return
	order.status = "called"
	customer.status = "called"
	_succeed(block_type, "%s님 아메리카노 완성 호출" % customer.name)

func _succeed(block_type: String, message: String) -> void:
	_append_log(block_type, "success", message)
	state.runtime.block_index += 1
	state.runtime.wait_remaining = 0.0
	state.runtime.has_target = false
	if state.runtime.block_index >= state.program.size():
		state.runtime.block_index = 0
		state.runtime.registers = {
			"customer_id": "",
			"order_id": "",
			"cup_id": "",
		}

func _fail(block_type: String, message: String) -> void:
	_append_log(block_type, "failure", message)
	state.runtime.status = "failed"
	state.runtime.failure = message
	state.runtime.has_target = false

func _idle(block_type: String, message: String) -> void:
	state.runtime.status = "idle"
	state.runtime.failure = ""
	var logs: Array = state.logs
	if logs.is_empty() or logs[-1].outcome != "waiting" or logs[-1].block_type != block_type:
		_append_log(block_type, "waiting", message)

func _append_log(block_type: String, outcome: String, message: String) -> void:
	state.logs.append({
		"id": state.next_log_id,
		"at": state.time,
		"block_type": block_type,
		"outcome": outcome,
		"message": message,
		"position": state.robot.position,
	})
	state.next_log_id += 1
	if state.logs.size() > 80:
		state.logs.pop_front()

func _find_by_id(items: Array, id: String) -> Dictionary:
	if id == "":
		return {}
	for item in items:
		if item.id == id:
			return item
	return {}

func _find_first_with_status(items: Array, status: String) -> Dictionary:
	for item in items:
		if item.status == status:
			return item
	return {}

func _find_order_for_customer(customer_id: String) -> Dictionary:
	for order in state.orders:
		if order.customer_id == customer_id:
			return order
	return {}

func _same_point(a: Vector2, b: Vector2, tolerance := 0.08) -> bool:
	return absf(a.x - b.x) + absf(a.y - b.y) <= tolerance

func _move_toward(from: Vector2, to: Vector2, amount: float) -> Vector2:
	var next := from
	var dx := to.x - next.x
	if absf(dx) > 0.02:
		next.x += signf(dx) * minf(absf(dx), amount)
		return next
	var dy := to.y - next.y
	if absf(dy) > 0.02:
		next.y += signf(dy) * minf(absf(dy), amount)
	return next

func _direction_toward(from: Vector2, to: Vector2) -> String:
	var difference := to - from
	if absf(difference.x) > absf(difference.y):
		return "east" if difference.x > 0.0 else "west"
	return "south" if difference.y > 0.0 else "north"
