class_name BlockCatalog
extends RefCounted

const CATALOG: Array[Dictionary] = [
	{"type": "find_customer", "label": "대상 찾기 [대기 손님]", "group": "대상"},
	{"type": "find_pos", "label": "대상 찾기 [POS]", "group": "대상"},
	{"type": "move_pos", "label": "이동 [POS]", "group": "이동"},
	{"type": "face_customer", "label": "바라보기 [손님]", "group": "이동"},
	{"type": "take_order", "label": "주문 받기 [손님] [POS]", "group": "행동"},
	{"type": "find_order", "label": "대상 찾기 [제조 대기 주문]", "group": "대상"},
	{"type": "start_order", "label": "제조 시작 [주문]", "group": "행동"},
	{"type": "find_cup", "label": "대상 찾기 [빈 컵]", "group": "대상"},
	{"type": "move_cup", "label": "이동 [컵]", "group": "이동"},
	{"type": "pick_cup", "label": "집기 [컵]", "group": "행동"},
	{"type": "find_machine", "label": "대상 찾기 [커피 머신]", "group": "대상"},
	{"type": "move_machine", "label": "이동 [머신]", "group": "이동"},
	{"type": "place_machine", "label": "놓기 [머신 슬롯]", "group": "행동"},
	{"type": "press_brew", "label": "버튼 누르기 [추출]", "group": "행동"},
	{"type": "wait_brew", "label": "대기 [3초]", "group": "흐름"},
	{"type": "find_drink", "label": "대상 찾기 [완성 음료]", "group": "대상"},
	{"type": "pick_drink", "label": "집기 [음료]", "group": "행동"},
	{"type": "find_pickup", "label": "대상 찾기 [픽업대]", "group": "대상"},
	{"type": "move_pickup", "label": "이동 [픽업대]", "group": "이동"},
	{"type": "place_pickup", "label": "놓기 [픽업대]", "group": "행동"},
	{"type": "call_order", "label": "완성 호출 [작업 주문]", "group": "행동"},
]

static func canonical_program() -> Array[String]:
	var program: Array[String] = []
	for block in CATALOG:
		program.append(block.type)
	return program

static func label_for(block_type: String) -> String:
	for block in CATALOG:
		if block.type == block_type:
			return block.label
	return block_type
