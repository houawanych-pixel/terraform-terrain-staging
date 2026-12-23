extends Node
## One place that every input source writes to: keys, gamepad, touch and tests.

const ACTIONS := ["jump", "twirl", "pound", "fire"]
var held := {}
var latched := {}
var released := {}
var touch_move := Vector2.ZERO
var touch_active := false
var cam_delta := Vector2.ZERO   # touch/mouse drag, consumed each frame
var test_mode := false
var test_move := Vector2.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_act("mv_l", [KEY_A, KEY_LEFT], [], JOY_AXIS_LEFT_X, -1.0)
	_act("mv_r", [KEY_D, KEY_RIGHT], [], JOY_AXIS_LEFT_X, 1.0)
	_act("mv_u", [KEY_W, KEY_UP], [], JOY_AXIS_LEFT_Y, -1.0)
	_act("mv_d", [KEY_S, KEY_DOWN], [], JOY_AXIS_LEFT_Y, 1.0)
	_act("cam_l", [KEY_Q], [], JOY_AXIS_RIGHT_X, -1.0)
	_act("cam_r", [KEY_E], [], JOY_AXIS_RIGHT_X, 1.0)
	_act("cam_u", [KEY_R], [], JOY_AXIS_RIGHT_Y, -1.0)
	_act("cam_d", [KEY_F], [], JOY_AXIS_RIGHT_Y, 1.0)
	_act("jump", [KEY_SPACE], [JOY_BUTTON_A])
	_act("twirl", [KEY_SHIFT, KEY_K], [JOY_BUTTON_B, JOY_BUTTON_RIGHT_SHOULDER])
	_act("pound", [KEY_C, KEY_L], [JOY_BUTTON_X, JOY_BUTTON_LEFT_SHOULDER])
	_act("fire", [KEY_J, KEY_V], [JOY_BUTTON_Y])
	_act("pad_a", [], [JOY_BUTTON_A])
	_act("pad_b", [], [JOY_BUTTON_B])
	_act("pad_x", [], [JOY_BUTTON_X])
	_act("pad_y", [], [JOY_BUTTON_Y])
	_act("pad_lb", [], [JOY_BUTTON_LEFT_SHOULDER])
	_act("pad_rb", [], [JOY_BUTTON_RIGHT_SHOULDER])
	_act("pad_start", [KEY_ENTER], [JOY_BUTTON_START])
	_act("pad_back", [KEY_TAB], [JOY_BUTTON_BACK])
	for a in ACTIONS:
		held[a] = false
		latched[a] = false
		released[a] = false

func _act(action: String, keys: Array, buttons: Array = [], axis: int = -1, axis_val: float = 0.0) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.3)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		InputMap.action_add_event(action, e)
	if axis >= 0:
		var e := InputEventJoypadMotion.new()
		e.axis = axis
		e.axis_value = axis_val
		InputMap.action_add_event(action, e)

func _unhandled_input(event: InputEvent) -> void:
	for a in ACTIONS:
		if event.is_action_pressed(a):
			press(a)
		elif event.is_action_released(a):
			release(a)

func press(a: String) -> void:
	held[a] = true
	latched[a] = true

func release(a: String) -> void:
	if held[a]:
		released[a] = true
	held[a] = false

func take_release(a: String) -> bool:
	var v: bool = released[a]
	released[a] = false
	return v

func take(a: String) -> bool:
	var v: bool = latched[a]
	latched[a] = false
	return v

func clear() -> void:
	for a in ACTIONS:
		held[a] = false
		latched[a] = false
		released[a] = false
	touch_move = Vector2.ZERO
	touch_active = false
	test_move = Vector2.ZERO
	cam_delta = Vector2.ZERO

func get_move() -> Vector2:
	if test_mode:
		return test_move
	if touch_active:
		return touch_move
	return Input.get_vector("mv_l", "mv_r", "mv_u", "mv_d")

func get_cam() -> Vector2:
	var v := Input.get_vector("cam_l", "cam_r", "cam_u", "cam_d")
	return v
