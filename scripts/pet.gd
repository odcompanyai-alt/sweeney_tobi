extends Node2D
## Tobi — a tiny desktop pet.
## One node draws the whole character from part sprites (assets/parts),
## runs a small behaviour state machine and moves its own borderless,
## transparent, always-on-top window around the screen.

const PartData := preload("res://scripts/part_data.gd")
const Widgets := preload("res://scripts/widgets.gd")
const Autostart := preload("res://scripts/autostart.gd")

const BASE_SIZE := Vector2(380, 340)   # window size at scale 1 (units)
const FEET := Vector2(190, 334)        # where the feet touch the ground inside the window
const WALK_SPEED := 34.0               # units/s
const GRAVITY := 2600.0                # units/s^2
const LOGO_WIDTH := 320.0              # stamped logo width (units), about twice Tobi
const STAMP_LIFE := 3.0                # seconds the stamped logo stays on screen
const COL_STAMP := Color("#b51f2b")
const SETTINGS_PATH := "user://settings.cfg"
const SIZE_LEVELS := [0.75, 1.0, 1.4, 1.9]
const SIZE_NAMES := ["작게", "보통", "크게", "아주 크게"]
const BOX_LINES := [
	"여러분 여러분!",
	"God, That's Good!",
	"드셔봐요, 러빗부인 파이\n비교할 수 없이 맛있어",
]
const WALK_SHOUT := "우와~~~"
const CALM := ["idle", "walk", "look", "wave", "hop", "petted", "poke", "pout", "sit", "watch", "goto", "offer", "timekeep", "count"]
const WIDGET_KINDS := ["memo", "todo", "stopwatch", "calc"]
const WIDGET_LABELS := ["할 일", "메모", "스톱워치", "계산기"]
const WIDGET_GREETINGS := {"todo": "할 일 같이 해요!", "memo": "뭐 적을 거예요?", "stopwatch": "시간 재 볼까요?", "calc": "계산은 저한테 맡기세요!", "lines": "어떤 말을 가르쳐 줄 거예요?", "home": "몇 시에 집에 가요?"}
const TICK_LINES := ["째깍째깍…", "시간은 금이에요!", "파이 굽는 시간 재는 중!", "똑딱똑딱~"]
const COUNT_LINES := ["음…", "하나, 둘…", "흠흠", "?"]
const COIN_LINES := ["계산 끝!", "정확해요!", "러빗 부인께 보고할게요!"]
const CHEER_LINES := ["해냈다!", "최고예요!", "하나 끝!", "잘했어요!", "멋져요!"]
const CONFETTI_COLORS := [Color("#ff698c"), Color("#ffd65a"), Color("#7fb6ff"), Color("#9ad48a"), Color("#e8743b")]
const LONG_PRESS := 0.55
const LAUNCHER_LIFE := 6.0
const LAUNCHER_ZOOM := 1.45                 # button/icon size multiplier
const LAUNCHER_CARD := Rect2(-134, -280, 268, 96)   # backing panel (units, around the anchor)
const PETTABLE := ["idle", "walk", "look", "wave", "hop", "petted"]

const COL_OUTLINE := Color("#4a3228")
const COL_EYE := Color("#1a1618")
const COL_LINE := Color("#e8743b")
const COL_NOSE := Color("#cd845c")
const COL_MOUTH := Color("#962e34")
const COL_TONGUE := Color("#ff8c8c")
const COL_BLUSH := Color("#ff8c99")
const COL_HAIR_DARK := Color("#c88d56")
const COL_HEART := Color("#ff698c")
const COL_SPARK := Color("#ffd65a")
const COL_SWEAT := Color("#8cc8ff")
const COL_DUST := Color("#e8ddd0")
const COL_ANGER := Color("#e8434f")
const COL_TEXT := Color("#5a6f9a")
const NOTE_COLORS := [Color("#ff8fb1"), Color("#7fb6ff"), Color("#9ad48a"), Color("#ffb85c")]

# face name -> [eyes, mouth, brows]
const FACES := {
	"normal": ["open", "smile", "soft"],
	"happy": ["happy", "open_smile", "raised"],
	"hehe": ["happy", "smile", "soft"],
	"surprised": ["big", "o", "raised"],
	"shout": ["open", "talk", "angry"],
	"worried": ["teary", "wavy", "worried"],
	"dizzy": ["dizzy", "wavy", "worried"],
	"effort": ["squint", "flat", "angry"],
	"shy": ["squint", "wavy", "worried"],
	"sleep": ["closed", "o_small", "soft"],
	"yawn": ["closed", "talk", "raised"],
	"pout": ["open", "pout", "angry"],
	"drunk": ["closed", "open_smile", "worried"],
	"sad": ["teary", "frown", "worried"],
}

enum { M_TODO, M_MEMO, M_STOPWATCH, M_CALC, M_BOX, M_WIG, M_DRINK, M_PIE, M_STAMP, M_WAVE, M_HOP, M_SLEEP, M_STILL, M_WALK_ONLY, M_LINES, M_HOME, M_AUTOSTART, M_QUIT, M_SIZE0 = 100 }


class Pose:
	var root := Vector2.ZERO        # whole-character offset (anchor space)
	var root_rot := 0.0
	var rot_pivot := Vector2.ZERO
	var squash := Vector2.ONE       # scale around the feet
	var body_off := Vector2.ZERO
	var body_rot := 0.0
	var head_off := Vector2.ZERO
	var head_rot := 0.0
	var arm_l := 12.0               # degrees, 0 = hanging down
	var arm_r := -12.0
	var arms_front := false
	var foot_l := Vector2.ZERO
	var foot_r := Vector2.ZERO
	var scarf_rot := 0.0
	var face := "normal"
	var look := Vector2.ZERO
	var blush := 0.3
	var mouth_open := 0.0
	var nose_bubble := 0.0
	var nose_red := 0.0
	var dizzy := false
	var prop := ""                 # held sprite: "whiskey" / "pie"
	var prop_hand := "r"           # "r" or "both"
	var prop_rot := 0.0
	var prop_off := Vector2.ZERO
	var prop_scale := 1.0


class Particle:
	var kind := ""
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var grav := 0.0
	var life := 1.0
	var max_life := 1.0
	var size := 1.0
	var rot := 0.0
	var spin := 0.0
	var text := ""
	var color := Color.WHITE


var tex := {}
var logo_tex: Texture2D
var font: SystemFont
var bubble_style := StyleBoxFlat.new()
var menu: PopupMenu
var actions_menu: PopupMenu
var size_menu: PopupMenu
var options_menu: PopupMenu
var launcher_style := StyleBoxFlat.new()

var size_level := 1
var auto_scale := 1.0
var pet_scale := 1.0
var stay_still := false
var autostart_on := false
var line_timer := 40.0          # next time Tobi says one of the user's own lines
var walk_only := false          # no surprise actions: just strolling (and resting)
var view_xf := Transform2D.IDENTITY

var pos := Vector2.ZERO        # anchor (feet on the ground) in screen pixels
var vel := Vector2.ZERO        # px/s while falling
var usable := Rect2i()
var screen_timer := 0.0

var state := ""
var st := 0.0
var state_dur := 0.0
var fired := {}
var last_action := ""
var pose := Pose.new()
var facing := 1.0
var side := 1.0
var char_off := Vector2.ZERO   # character offset from the anchor (used on the box)

var wig_attached := true
var wig_off := Vector2.ZERO
var wig_rot := 0.0
var wig_c := Vector2.ZERO      # free wig centre (character space)
var wig_vel := Vector2.ZERO
var wig_spin := 0.0
var wig_from := Vector2.ZERO

var box_visible := false
var box_scale := 0.0
var box_sq := 1.0
var box_closing := false
var box_line := 0
var stomp_end := 6.4

var bubble_text := ""
var bubble_t := 0.0
var bubble_left := 0.0
var bubble_rect := Rect2()

var particles: Array[Particle] = []
var blink_timer := 2.0
var blinking := 0.0
var t_total := 0.0

var pressing := false
var dragging := false
var press_screen := Vector2.ZERO
var grab := Vector2.ZERO
var swing := 0.0
var swing_vel := 0.0
var last_mouse := Vector2.ZERO
var last_mouse_vel := Vector2.ZERO
var mouse_hist: Array = []
var poke_times: Array[float] = []
var rub := 0.0
var last_rub := -10.0
var max_fall_speed := 0.0
var greet_after_land := true
var hic_time := -10.0

var first_date := ""            # "YYYY-MM-DD" of the first launch (local date)
var together_sec := 0.0       # total time Tobi has been on screen, kept across launches
var save_timer := 30.0
var hover_t := 0.0
var hover_shown := false

var widgets: Widgets
var widget_focus := ""          # "todo" / "memo": the widget Tobi keeps company
var memo_type_t := -10.0        # last time something was typed in the memo
var press_time := 0.0
var launcher_t := 99.0          # time since the long-press launcher opened
var launcher_off := Vector2.ZERO
var sw_last_min := 0
var sulk_t := -100.0            # last time Tobi asked about a widget out of reach
var sulk_key := Vector2i(-99999, -99999)
var calc_key_t := -10.0
var calc_keys := 0
var calc_value := 0.0

var stamp_t := 99.0            # time since the logo was stamped
var stamp_pos := Vector2.ZERO  # logo centre (anchor space)
var stamp_rot := 0.0

var last_region := Rect2i()
var region_full := false


# ======================================================================
# Setup
# ======================================================================

func _ready() -> void:
	randomize()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for part_name in PartData.PIVOTS:
		tex[part_name] = _load_mipmapped("res://assets/parts/%s.png" % part_name)
	logo_tex = _load_mipmapped("res://assets/logo/sweeney_logo.png")

	font = SystemFont.new()
	font.font_names = PackedStringArray(["Apple SD Gothic Neo", "Malgun Gothic", "Noto Sans CJK KR", "NanumGothic", "sans-serif"])
	font.font_weight = 800
	bubble_style.bg_color = Color.WHITE
	bubble_style.border_color = COL_OUTLINE
	bubble_style.anti_aliasing = true
	launcher_style.border_color = COL_OUTLINE
	launcher_style.anti_aliasing = true
	launcher_style.shadow_color = Color(0, 0, 0, 0.12)

	_load_settings()
	_build_menu()
	widgets = Widgets.new()
	add_child(widgets)
	widgets.setup(auto_scale)
	widgets.todo_completed.connect(_on_todo_completed)
	widgets.memo_typed.connect(_on_memo_typed)
	widgets.stopwatch_changed.connect(_on_stopwatch_changed)
	widgets.stopwatch_reset.connect(_on_stopwatch_reset)
	widgets.stopwatch_lap.connect(_on_stopwatch_lap)
	widgets.calc_key.connect(_on_calc_key)
	widgets.calc_result.connect(_on_calc_result)
	widgets.focused.connect(_on_widget_focused)
	widgets.closed.connect(_on_widget_closed)
	widgets.line_added.connect(_on_line_added)
	widgets.home_saved.connect(_on_home_saved)
	if Autostart.supported():
		autostart_on = Autostart.is_enabled()
		if autostart_on:
			Autostart.refresh()
	_refresh_screen()
	_apply_scale()
	last_mouse = Vector2(DisplayServer.mouse_get_position())

	# drop in from the top of the screen
	pos = Vector2(
		randf_range(usable.position.x + 120.0, usable.end.x - 120.0),
		usable.position.y + 160.0 * pet_scale)
	vel = Vector2.ZERO
	_enter("fall")


func _load_mipmapped(path: String) -> Texture2D:
	var src: Texture2D = load(path)
	var img := src.get_image()
	if img.is_compressed():
		img.decompress()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		size_level = clampi(int(cfg.get_value("pet", "size", 1)), 0, SIZE_LEVELS.size() - 1)
		stay_still = bool(cfg.get_value("pet", "stay_still", false))
		walk_only = bool(cfg.get_value("pet", "walk_only", false))
		together_sec = float(cfg.get_value("pet", "together_sec", 0.0))
		first_date = str(cfg.get_value("pet", "first_date", ""))
	auto_scale = DisplayServer.screen_get_scale()
	if OS.get_name() == "Windows":
		auto_scale = clampf(DisplayServer.screen_get_dpi() / 96.0, 1.0, 3.0)
	pet_scale = SIZE_LEVELS[size_level] * auto_scale
	if first_date.is_empty():
		first_date = Time.get_date_string_from_system()
		_save_settings()


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("pet", "size", size_level)
	cfg.set_value("pet", "stay_still", stay_still)
	cfg.set_value("pet", "walk_only", walk_only)
	cfg.set_value("pet", "together_sec", together_sec)
	cfg.set_value("pet", "first_date", first_date)
	cfg.save(SETTINGS_PATH)


func _build_menu() -> void:
	menu = PopupMenu.new()
	# work tools stay on the first level
	menu.add_check_item("할 일 목록", M_TODO)
	menu.add_check_item("메모장", M_MEMO)
	menu.add_check_item("스톱워치", M_STOPWATCH)
	menu.add_check_item("계산기", M_CALC)
	menu.add_item("귀가 시간 설정…", M_HOME)
	menu.add_separator()

	actions_menu = _submenu("액션", [
		["박스 위에서 외치기", M_BOX], ["가발 벗기", M_WIG], ["위스키 마시기", M_DRINK],
		["파이 서빙하기", M_PIE], ["로고 도장 쾅!", M_STAMP], ["손 흔들기", M_WAVE],
		["깡총 뛰기", M_HOP], ["낮잠 자기", M_SLEEP]])
	menu.add_item("대사 가르치기…", M_LINES)
	menu.add_separator()

	size_menu = _submenu("크기", [])
	for i in SIZE_LEVELS.size():
		size_menu.add_radio_check_item(SIZE_NAMES[i], M_SIZE0 + i)
	options_menu = _submenu("설정", [])
	options_menu.add_check_item("제자리에 있기 (걷지 않기)", M_STILL)
	options_menu.add_check_item("산책만 하기 (돌발 모션 끄기)", M_WALK_ONLY)
	if Autostart.supported():
		options_menu.add_check_item("컴퓨터 켤 때 자동 실행", M_AUTOSTART)
	menu.add_separator()
	menu.add_item("종료", M_QUIT)
	menu.id_pressed.connect(_on_menu)
	add_child(menu)


## Adds a hover-to-open submenu to the main menu; its items go to _on_menu too.
func _submenu(label: String, items: Array) -> PopupMenu:
	var sub := PopupMenu.new()
	for it in items:
		sub.add_item(str(it[0]), int(it[1]))
	sub.id_pressed.connect(_on_menu)
	menu.add_child(sub)
	menu.add_submenu_node_item(label, sub)
	return sub


func _set_checked(m: PopupMenu, id: int, on: bool) -> void:
	var i := m.get_item_index(id)
	if i >= 0:
		m.set_item_checked(i, on)


func _sync_menu() -> void:
	for i in SIZE_LEVELS.size():
		_set_checked(size_menu, M_SIZE0 + i, i == size_level)
	_set_checked(options_menu, M_STILL, stay_still)
	_set_checked(options_menu, M_WALK_ONLY, walk_only)
	_set_checked(options_menu, M_AUTOSTART, autostart_on)
	_set_checked(menu, M_TODO, widgets.is_open("todo"))
	_set_checked(menu, M_MEMO, widgets.is_open("memo"))
	_set_checked(menu, M_STOPWATCH, widgets.is_open("stopwatch"))
	_set_checked(menu, M_CALC, widgets.is_open("calc"))


func _open_menu() -> void:
	_sync_menu()
	menu.reset_size()
	menu.popup(Rect2i(DisplayServer.mouse_get_position(), Vector2i.ZERO))


func _on_menu(id: int) -> void:
	match id:
		M_TODO: _toggle_widget("todo")
		M_MEMO: _toggle_widget("memo")
		M_STOPWATCH: _toggle_widget("stopwatch")
		M_CALC: _toggle_widget("calc")
		M_BOX: _start_action("box")
		M_WIG: _start_action("wig")
		M_DRINK: _start_action("drink")
		M_PIE: _start_action("pie")
		M_STAMP: _start_action("stamp")
		M_WAVE: _start_action("wave")
		M_HOP: _start_action("hop")
		M_SLEEP: _start_action("sleep")
		M_STILL:
			stay_still = not stay_still
			_save_settings()
		M_LINES:
			_toggle_widget("lines")
		M_HOME:
			_toggle_widget("home")
		M_AUTOSTART:
			var err := Autostart.set_enabled(not autostart_on)
			if err.is_empty():
				autostart_on = not autostart_on
				_say("컴퓨터 켜면 저도 같이 나올게요!" if autostart_on else "자동 실행을 껐어요", 2.2)
			else:
				_say(err, 2.6)
		M_WALK_ONLY:
			walk_only = not walk_only
			_save_settings()
			if walk_only and state in CALM:
				_cleanup_specials()
				_enter("idle")
		M_QUIT:
			_save_settings()
			widgets.save()
			get_tree().quit()
		_:
			if id >= M_SIZE0:
				size_level = id - M_SIZE0
				pet_scale = SIZE_LEVELS[size_level] * auto_scale
				_apply_scale()
				_save_settings()


func _start_action(action: String) -> void:
	if state in ["drag", "fall"]:
		return
	_cleanup_specials()
	_enter(action)


func _apply_scale() -> void:
	get_window().size = Vector2i((BASE_SIZE * pet_scale).round())
	view_xf = Transform2D(0.0, Vector2(pet_scale, pet_scale), 0.0, FEET * pet_scale)
	bubble_style.set_border_width_all(maxi(1, roundi(2.0 * pet_scale)))
	bubble_style.set_corner_radius_all(roundi(10.0 * pet_scale))
	launcher_style.set_border_width_all(maxi(1, roundi(2.0 * pet_scale)))
	launcher_style.set_corner_radius_all(roundi(18.0 * pet_scale))
	launcher_style.shadow_size = roundi(4.0 * pet_scale)
	last_region = Rect2i()
	region_full = false


func _refresh_screen() -> void:
	usable = DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())


# ======================================================================
# Main loop
# ======================================================================

func _process(delta: float) -> void:
	var d := minf(delta, 0.05)
	t_total += d
	together_sec += delta
	save_timer -= delta
	if save_timer <= 0.0:
		save_timer = 30.0
		_save_settings()
	screen_timer -= d
	if screen_timer <= 0.0:
		screen_timer = 0.5
		_refresh_screen()

	_poll_mouse(d)
	pose = Pose.new()
	st += d
	match state:
		"idle": _st_idle(d)
		"walk": _st_walk(d)
		"look": _st_look(d)
		"wave": _st_wave(d)
		"hop": _st_hop(d)
		"box": _st_box(d)
		"wig": _st_wig(d)
		"drink": _st_drink(d)
		"pie": _st_pie(d)
		"stamp": _st_stamp(d)
		"goto": _st_goto(d)
		"sit": _st_sit(d)
		"watch": _st_watch(d)
		"cheer": _st_cheer(d)
		"offer": _st_offer(d)
		"timekeep": _st_timekeep(d)
		"record": _st_record(d)
		"count": _st_count(d)
		"coins": _st_coins(d)
		"sulk": _st_sulk(d)
		"hometime": _st_hometime(d)
		"sleep": _st_sleep(d)
		"wake": _st_wake(d)
		"poke": _st_poke(d)
		"pout": _st_pout(d)
		"petted": _st_petted(d)
		"drag": _st_drag(d)
		"fall": _st_fall(d)
		"land": _st_land(d)
		"dizzy": _st_dizzy(d)

	_update_blink(d)
	_update_particles(d)
	_update_box(d)
	stamp_t += d
	launcher_t += d
	if bubble_left > 0.0:
		bubble_left -= d
		bubble_t += d
	rub = maxf(0.0, rub - 300.0 * d)
	_update_hover(d)
	_update_custom_lines(d)

	_apply_window()
	_update_passthrough()
	queue_redraw()


func _enter(s: String) -> void:
	state = s
	st = 0.0
	fired.clear()
	match s:
		"idle":
			state_dur = randf_range(2.5, 6.0)
		"walk":
			state_dur = randf_range(3.0, 7.0)
			if randf() < 0.5:
				facing = -facing
		"sleep":
			state_dur = randf_range(10.0, 18.0)
		"petted":
			rub = 0.0
		"wig":
			wig_attached = true
			wig_rot = 0.0
			wig_off = Vector2.ZERO
		"stamp":
			# make room so the whole logo lands on screen; Tobi stays where he is
			var s_px := pet_scale
			var half := (LOGO_WIDTH * 0.5 + 12.0) * s_px
			var target := clampf(pos.x, usable.position.x + half, maxf(usable.position.x + half, usable.end.x - half))
			char_off.x = (pos.x - target) / s_px
			pos.x = target
		"box":
			var s_px := pet_scale
			side = facing
			var probe := pos.x + 70.0 * side * s_px
			if probe > usable.end.x - 50.0 * s_px or probe < usable.position.x + 50.0 * s_px:
				side = -side
			facing = side
			pos.x += 42.0 * side * s_px
			char_off = Vector2(-42.0 * side, 0.0)
			box_visible = true
			box_closing = false
			box_scale = 0.0
			box_sq = 1.0
			box_line = randi() % BOX_LINES.size()
			stomp_end = randf_range(4.2, 5.0)


func _once(key: String) -> bool:
	if fired.has(key):
		return false
	fired[key] = true
	return true


func _pick_next() -> void:
	if _active_widget() != null and _widget_too_high() and _should_sulk():
		_enter("sulk")
		return
	var tx := _widget_target_x()
	if not is_nan(tx):
		if absf(tx - pos.x) > 6.0 * pet_scale:
			_enter("goto")
			return
		if _arrive_widget():
			return
	if walk_only:
		_enter("idle" if stay_still or not is_nan(tx) else "walk")
		return
	var opts := {
		"walk": 0.0 if stay_still else 36.0,
		"look": 10.0,
		"wave": 8.0,
		"box": 12.0,
		"wig": 10.0,
		"drink": 7.0,
		"pie": 8.0,
		"hop": 9.0,
		"sleep": 6.0,
	}
	if last_action in opts and last_action != "walk":
		opts[last_action] = 0.0
	if not is_nan(tx):
		opts["walk"] = 0.0
	var total := 0.0
	for k in opts:
		total += float(opts[k])
	var r := randf() * total
	for k in opts:
		r -= float(opts[k])
		if r <= 0.0:
			last_action = k
			_enter(k)
			return
	_enter("idle")


func _cleanup_specials() -> void:
	if stamp_t < STAMP_LIFE:
		stamp_pos.x -= char_off.x
		stamp_t = maxf(stamp_t, STAMP_LIFE - 0.25)
	if char_off != Vector2.ZERO:
		pos.x += char_off.x * pet_scale
		char_off = Vector2.ZERO
	if box_visible:
		box_closing = true
	if not wig_attached:
		_spawn_spark(_anchor_of(Vector2(0, -130)))
	wig_attached = true
	wig_rot = 0.0
	wig_off = Vector2.ZERO
	bubble_left = 0.0


func _check_ground() -> bool:
	if absf(pos.y - float(usable.end.y)) > 2.0:
		vel = Vector2.ZERO
		max_fall_speed = 0.0
		greet_after_land = false
		_enter("fall")
		return true
	return false


# ======================================================================
# Behaviours
# ======================================================================

func _breathe() -> void:
	var b := sin(st * 2.6)
	pose.squash = Vector2(1.0 - b * 0.012, 1.0 + b * 0.018)
	pose.arm_l = 12.0 + b * 3.0
	pose.arm_r = -pose.arm_l
	pose.scarf_rot = sin(st * 1.7) * 0.06


func _st_idle(_d: float) -> void:
	_breathe()
	pose.head_rot = sin(st * 1.1) * 0.035
	if _check_ground():
		return
	if st > state_dur:
		_pick_next()


func _walk_pose(ph: float) -> float:
	var s := sin(ph)
	pose.root.y = -absf(s) * 3.0
	pose.root_rot = s * 0.06
	pose.foot_l = Vector2(2.0 * s, -maxf(0.0, s) * 5.0)
	pose.foot_r = Vector2(-2.0 * s, -maxf(0.0, -s) * 5.0)
	pose.arm_l = 12.0 + s * 22.0
	pose.arm_r = -12.0 + s * 22.0
	pose.head_rot = -s * 0.04
	pose.scarf_rot = -s * 0.15
	return s


func _st_walk(d: float) -> void:
	var s := _walk_pose(st * 8.0)

	var px := pet_scale
	pos.x += facing * WALK_SPEED * px * d
	var left := usable.position.x + 60.0 * px
	var right := usable.end.x - 60.0 * px
	if pos.x < left:
		pos.x = left
		facing = 1.0
	elif pos.x > right:
		pos.x = right
		facing = -1.0

	if fmod(st, 1.6) < d and randf() < 0.5:
		_spawn_note()
	if not walk_only and st > 1.0 and randf() < d * 0.06:
		_enter("stamp")
		return

	# every now and then, out of nowhere: "우와~~~"
	if not walk_only and bubble_left <= 0.0 and st > 0.8 and randf() < d * 0.15:
		_say(WALK_SHOUT, 1.6)
		_spawn_spark(_anchor_of(Vector2(randf_range(-30, 30), -150)))
	if bubble_text == WALK_SHOUT and bubble_left > 0.0:
		pose.face = "happy"
		pose.blush = 0.7
		pose.arm_l = 110.0 + s * 15.0
		pose.arm_r = -110.0 + s * 15.0
		pose.look.y = -0.6

	if _check_ground():
		return
	if st > state_dur:
		_enter("idle")


func _st_look(_d: float) -> void:
	_breathe()
	var lx := 0.0
	if st < 0.9:
		lx = -_smooth((st - 0.1) / 0.3)
	elif st < 1.9:
		lx = lerpf(-1.0, 1.0, _smooth((st - 0.9) / 0.4))
	else:
		lx = 1.0 - _smooth((st - 1.9) / 0.3)
	pose.look.x = lx
	pose.head_rot = lx * 0.07
	if st > 2.3 and _once("q"):
		_spawn_text(_anchor_of(Vector2(28, -150)), "?", 16.0, COL_TEXT)
	if st > 3.0:
		_enter("idle")


func _st_wave(_d: float) -> void:
	var dur := 2.4
	var up := _smooth(st / 0.25) * (1.0 - _smooth((st - dur + 0.3) / 0.3))
	pose.face = "happy"
	pose.blush = 0.6
	pose.arm_r = lerpf(-12.0, -150.0 + sin(st * 14.0) * 22.0, up)
	pose.arm_l = 12.0
	pose.head_rot = -0.07 * up + sin(st * 3.0) * 0.03
	pose.root.y = -absf(sin(st * 7.0)) * 1.5 * up
	pose.scarf_rot = sin(st * 7.0) * 0.08
	if st > 0.4 and _once("heart"):
		_spawn_heart(_anchor_of(Vector2(32, -120)))
	if st > dur:
		_enter("idle")


func _st_hop(_d: float) -> void:
	var cyc := 0.62
	var k := int(st / cyc)
	if k >= 2:
		_enter("idle")
		return
	var f := fmod(st, cyc) / cyc
	pose.face = "happy"
	pose.blush = 0.6
	if f < 0.18:
		var a := f / 0.18
		pose.squash = Vector2(1.0 + 0.12 * a, 1.0 - 0.15 * a)
		pose.arm_l = 12.0 + 20.0 * a
	elif f < 0.82:
		var g := (f - 0.18) / 0.64
		pose.root.y = -sin(g * PI) * 26.0
		pose.squash = Vector2(0.92, 1.1).lerp(Vector2.ONE, g)
		pose.arm_l = 12.0 + 140.0 * sin(g * PI)
		pose.foot_l.y = -2.0
		pose.foot_r.y = -2.0
		pose.scarf_rot = -sin(g * PI) * 0.3
	else:
		var a := 1.0 - (f - 0.82) / 0.18
		pose.squash = Vector2(1.0 + 0.12 * a, 1.0 - 0.14 * a)
		if _once("land%d" % k):
			_dust_burst(_anchor_of(Vector2.ZERO), 3)
			_spawn_spark(_anchor_of(Vector2(randf_range(-35, 35), randf_range(-140, -100))))
	pose.arm_r = -pose.arm_l


## Tobias climbs onto Pirelli's elixir crate and stomps for attention.
func _st_box(_d: float) -> void:
	var sd := side
	var top := Vector2(42.0 * sd, -40.0)
	pose.blush = 0.45
	if st < 0.45:
		box_scale = _ease_out_back(st / 0.45)
		pose.look.x = 1.0
		pose.face = "surprised" if st > 0.1 else "normal"
		if _once("poof"):
			_dust_burst(Vector2(0, -4), 6)
			_spawn_text(_anchor_of(Vector2(0, -152)), "!", 18.0, COL_LINE)
		_breathe()
	elif st < 0.75:
		box_scale = 1.0
		var a := _smooth((st - 0.45) / 0.3)
		pose.squash = Vector2(1.0 + 0.12 * a, 1.0 - 0.15 * a)
		pose.arm_l = 12.0 + 25.0 * a
		pose.arm_r = -pose.arm_l
		pose.face = "happy"
		pose.look.x = 1.0
	elif st < 1.25:
		var g := (st - 0.75) / 0.5
		pose.root = Vector2(top.x * g, top.y * g - sin(g * PI) * 30.0)
		pose.squash = Vector2(0.92, 1.1).lerp(Vector2.ONE, g)
		pose.arm_l = 150.0
		pose.arm_r = -150.0
		pose.foot_l.y = -2.0
		pose.foot_r.y = -2.0
		pose.face = "happy"
	elif st < 1.45:
		pose.root = top
		var a := exp(-(st - 1.25) * 12.0)
		pose.squash = Vector2(1.0 + 0.16 * a, 1.0 - 0.18 * a)
		pose.face = "happy"
		if _once("land1"):
			box_sq = 0.88
			_dust_burst(Vector2(0, -40), 4)
	elif st < stomp_end:
		var sp := st - 1.45
		pose.root = top
		var cyc := 0.34
		var n := int(sp / cyc)
		var f := fmod(sp, cyc) / cyc
		var lift := 0.0
		if f < 0.55:
			lift = sin(f / 0.55 * PI * 0.5) * 8.0
		else:
			lift = 8.0 * (1.0 - pow((f - 0.55) / 0.45, 2.0))
		if n % 2 == 0:
			pose.foot_l.y = -lift
		else:
			pose.foot_r.y = -lift
		var imp := exp(-f * 10.0)
		pose.squash = Vector2(1.0 + 0.05 * imp, 1.0 - 0.07 * imp)
		pose.body_off.y = imp * 1.5
		if n > 0 and _once("stomp%d" % n):
			box_sq = 0.93
			var fx := -11.0 if (n - 1) % 2 == 0 else 11.0
			_dust_burst(_anchor_of(Vector2(fx, 0)), 2)
		pose.arm_r = -150.0 + sin(sp * 9.0) * 14.0
		pose.arm_l = 30.0 + sin(sp * PI / cyc) * 25.0
		pose.face = "shout"
		pose.mouth_open = 0.4 + 0.6 * absf(sin(sp * 11.0))
		pose.head_rot = sin(sp * PI / cyc) * 0.05
		pose.scarf_rot = sin(sp * PI / cyc) * 0.2
		_say(BOX_LINES[box_line], 0.3)
	elif st < stomp_end + 0.6:
		var g := (st - stomp_end) / 0.6
		pose.root = top + Vector2(0, -sin(g * PI) * 7.0)
		pose.arm_l = 155.0
		pose.arm_r = -155.0
		pose.face = "happy"
		pose.blush = 0.8
		if _once("tada"):
			for i in 3:
				_spawn_spark(_anchor_of(Vector2(randf_range(-40, 40), randf_range(-170, -120))))
			_spawn_heart(_anchor_of(Vector2(-26, -150)))
			_spawn_heart(_anchor_of(Vector2(26, -150)))
	elif st < stomp_end + 1.1:
		var g := (st - stomp_end - 0.6) / 0.5
		pose.root = Vector2(top.x * (1.0 - g), top.y * (1.0 - g) - sin(g * PI) * 24.0)
		pose.arm_l = 120.0
		pose.arm_r = -120.0
		pose.face = "happy"
	elif st < stomp_end + 1.5:
		var g := (st - stomp_end - 1.1) / 0.4
		if _once("land2"):
			_dust_burst(_anchor_of(Vector2.ZERO), 4)
		var a := exp(-g * 5.0)
		pose.squash = Vector2(1.0 + 0.12 * a, 1.0 - 0.14 * a)
		pose.face = "hehe"
		box_scale = 1.0 - _smooth(g)
	else:
		box_visible = false
		box_scale = 0.0
		pos.x += char_off.x * pet_scale
		char_off = Vector2.ZERO
		_enter("idle")


## The wig pops off, Tobias is embarrassed, then tosses it back on.
func _st_wig(d: float) -> void:
	var head_c := Vector2(0, -118)
	pose.arms_front = true
	if st < 0.5:
		var a := _smooth(st / 0.5)
		pose.arm_l = lerpf(12.0, 150.0, a)
		pose.arm_r = -pose.arm_l
	elif st < 1.25:
		pose.arm_l = 150.0 + sin(st * 40.0) * 4.0
		pose.arm_r = -150.0 - sin(st * 40.0) * 4.0
		pose.face = "effort"
		pose.blush = 0.6
		wig_off.y = -1.5 - absf(sin(st * 30.0)) * 2.5
		pose.head_off.y = sin(st * 40.0) * 0.8
		pose.squash = Vector2(1.03, 0.97)
		if st > 0.6 and _once("sweat"):
			_spawn_sweat()
	else:
		if _once("pop"):
			wig_attached = false
			wig_off = Vector2.ZERO
			wig_rot = 0.0
			wig_c = head_c + Vector2(0, -2)
			wig_vel = Vector2(60.0, -380.0)
			wig_spin = 10.0
			_spawn_text(_anchor_of(Vector2(-20, -160)), "뽁!", 17.0, COL_LINE)
			for i in 3:
				_spawn_spark(_anchor_of(Vector2(randf_range(-30, 30), randf_range(-140, -110))))
		if st < 4.0:
			_wig_physics(d)

		if st < 2.2:
			var a := _smooth((st - 1.25) / 0.25)
			pose.arm_l = lerpf(150.0, 70.0, a)
			pose.arm_r = -pose.arm_l
			pose.face = "surprised"
			pose.look = Vector2(0, -1) if st < 1.8 else Vector2(1, 0.3)
			var k := exp(-(st - 1.25) * 8.0)
			pose.squash = Vector2(1.0 - 0.08 * k, 1.0 + 0.1 * k)
		elif st < 3.6:
			pose.arm_l = 150.0 + sin(st * 9.0) * 3.0
			pose.arm_r = -pose.arm_l
			pose.face = "shy"
			pose.blush = 1.0
			pose.root_rot = sin(st * 9.0) * 0.07
			if st < 3.4:
				_say("앗…! 보지 마세요!", 0.3)
			if st > 2.3 and _once("shine1"):
				_spawn_spark(_anchor_of(Vector2(-16, -126)))
			if st > 3.0 and _once("shine2"):
				_spawn_spark(_anchor_of(Vector2(-10, -132)))
		elif st < 4.0:
			var a := _smooth((st - 3.6) / 0.4)
			pose.look = Vector2(signf(wig_c.x), 0.4)
			pose.arm_l = lerpf(150.0, 40.0, a)
			pose.arm_r = -pose.arm_l
			pose.squash = Vector2(1.0 + 0.1 * a, 1.0 - 0.12 * a)
			pose.blush = 0.7
		elif st < 4.7:
			if _once("toss"):
				wig_from = wig_c
			var g := (st - 4.0) / 0.7
			wig_c = wig_from.lerp(head_c, g) + Vector2(0, -sin(g * PI) * 55.0)
			wig_rot = lerpf(0.0, TAU + 0.3, g)
			pose.arm_l = 140.0
			pose.arm_r = -140.0
			pose.face = "happy"
			pose.look = Vector2(0, -1)
		else:
			if _once("catch"):
				wig_attached = true
				wig_rot = 0.3
				wig_off = Vector2(3, 1)
				_spawn_spark(_anchor_of(Vector2(20, -150)))
			var g := st - 4.7
			if g < 2.2:
				# hair is back! credit goes to the miracle elixir
				var k := exp(-g * 8.0)
				var up := _smooth((g - 0.15) / 0.2)
				var hop := absf(sin(g * 7.0)) * up
				pose.root.y = -hop * 6.0
				pose.squash = Vector2(1.0 + 0.1 * k - hop * 0.03, 1.0 - 0.12 * k + hop * 0.04)
				pose.arm_l = lerpf(140.0, 158.0 + sin(g * 14.0) * 10.0, up)
				pose.arm_r = -158.0 - sin(g * 14.0 + 1.5) * 10.0 if up >= 1.0 else -pose.arm_l
				pose.face = "shout" if fmod(g, 0.9) < 0.6 else "happy"
				pose.mouth_open = 0.5 + 0.5 * absf(sin(g * 11.0))
				pose.blush = 0.8
				pose.scarf_rot = sin(g * 7.0) * 0.2
				wig_rot = 0.3 + sin(g * 14.0) * 0.06
				if g > 0.15:
					_say("기적같은 피렐리의 묘약!", 0.3)
				if fmod(g, 0.3) < d:
					_spawn_spark(_anchor_of(Vector2(randf_range(-45, 45), randf_range(-175, -115))))
				if g > 0.4 and _once("heart"):
					_spawn_heart(_anchor_of(Vector2(-34, -150)))
			else:
				var h := g - 2.2
				var fix := _smooth((h - 0.1) / 0.5)
				wig_rot = 0.3 * (1.0 - fix) + sin(h * 20.0) * 0.03 * exp(-h * 3.0)
				wig_off = Vector2(3, 1).lerp(Vector2.ZERO, fix)
				var adjust := 1.0 - _smooth((h - 0.6) / 0.3)
				pose.arm_l = lerpf(12.0, 150.0 + sin(h * 25.0) * 5.0, adjust)
				pose.arm_r = -pose.arm_l
				pose.face = "hehe"
				pose.blush = 0.7
				if h > 0.5 and _once("note"):
					_spawn_note()
				if h > 0.95:
					wig_rot = 0.0
					wig_off = Vector2.ZERO
					_enter("idle")


func _wig_physics(d: float) -> void:
	if wig_attached:
		return
	wig_vel.y += 1300.0 * d
	wig_c += wig_vel * d
	wig_rot += wig_spin * d
	if wig_c.y >= -32.0:
		wig_c.y = -32.0
		if wig_vel.y > 200.0:
			wig_vel.y = -wig_vel.y * 0.3
			wig_vel.x *= 0.6
			wig_spin *= 0.4
			_dust_burst(_anchor_of(Vector2(wig_c.x, 0)), 3)
		else:
			wig_vel = Vector2.ZERO
			wig_spin = 0.0
			wig_rot = lerp_angle(wig_rot, 0.0, 1.0 - exp(-10.0 * d))


## A swig of whiskey, a happy hiccup, and a lot of love for everyone.
func _st_drink(d: float) -> void:
	_breathe()
	pose.arms_front = true
	pose.prop = "whiskey"
	var tipsy := _smooth((st - 1.5) / 0.9)
	pose.blush = 0.3 + 0.7 * tipsy
	pose.nose_red = tipsy
	if st < 0.45:
		pose.prop_scale = _ease_out_back(st / 0.45)
		pose.arm_r = -40.0
		pose.face = "hehe"
		pose.look = Vector2(0.8, 0.3)
		if _once("pop"):
			_spawn_spark(_anchor_of(Vector2(34, -50)))
	elif st < 1.7:
		var a := _smooth((st - 0.45) / 0.3)
		pose.arm_r = lerpf(-40.0, -165.0, a)
		pose.prop_rot = lerpf(0.0, -1.45, a)
		pose.head_rot = 0.12 * a
		pose.face = "sleep"
		var gulp := absf(sin((st - 0.75) * 7.5))
		pose.squash = Vector2(1.0 - gulp * 0.015, 1.0 + gulp * 0.02)
		if st > 0.8 and _once("gulp1"):
			_spawn_text(_anchor_of(Vector2(-32, -128)), "꿀꺽", 12.0, COL_TEXT)
		if st > 1.25 and _once("gulp2"):
			_spawn_text(_anchor_of(Vector2(-36, -138)), "꿀꺽", 12.0, COL_TEXT)
	elif st < 2.4:
		var a := _smooth((st - 1.7) / 0.3)
		pose.arm_r = lerpf(-165.0, -60.0, a)
		pose.prop_rot = lerpf(-1.45, 0.3, a)
		pose.face = "happy"
		if _once("kya"):
			_say("캬~!", 0.7)
		if st > 2.1 and _once("hic1"):
			_hiccup()
	elif st < 5.6:
		var t := st - 2.4
		pose.face = "drunk"
		pose.root_rot = sin(t * 2.4) * 0.14
		pose.root.x = sin(t * 1.2) * 6.0
		pose.head_rot = sin(t * 2.4 + 0.8) * 0.12
		pose.foot_l.y = -maxf(0.0, sin(t * 4.8)) * 3.0
		pose.foot_r.y = -maxf(0.0, -sin(t * 4.8)) * 3.0
		pose.arm_r = -110.0 + sin(t * 4.0) * 25.0
		pose.prop_rot = 0.3 + sin(t * 4.0) * 0.3
		pose.arm_l = 70.0 + sin(t * 2.4) * 20.0
		pose.scarf_rot = sin(t * 2.4) * 0.25
		if t > 0.2 and t < 2.8:
			_say("정말 좋은 분이세요!", 0.3)
		if t > 2.0 and _once("hic2"):
			_hiccup()
		if fmod(t, 0.9) < d:
			_spawn_heart(_anchor_of(Vector2(randf_range(-30, 30), -140)))
	elif st < 6.2:
		var g := _smooth((st - 5.6) / 0.6)
		pose.prop_scale = 1.0 - g
		pose.arm_r = lerpf(-60.0, -12.0, g)
		pose.face = "hehe"
		if _once("poof"):
			_dust_burst(_anchor_of(Vector2(30, -60)), 3)
	else:
		_enter("idle")
		return
	var hk := t_total - hic_time
	if hk < 0.25:
		pose.root.y -= sin(hk / 0.25 * PI) * 5.0


func _hiccup() -> void:
	hic_time = t_total
	_spawn_text(_anchor_of(Vector2(30, -152)), "힉!", 14.0, COL_HEART)


## Proudly marches in with a fresh Lovett pie and serves it with a bow.
func _st_pie(d: float) -> void:
	var hold := -35.0
	pose.arms_front = true
	pose.prop = "pie"
	pose.prop_hand = "both"
	pose.prop_off = Vector2(0, -2)
	pose.face = "hehe"
	pose.blush = 0.5
	pose.arm_l = hold
	if st < 0.35:
		pose.arm_l = lerpf(12.0, hold, _smooth(st / 0.2))
		pose.prop_scale = _ease_out_back(st / 0.35)
		if _once("ta"):
			_spawn_text(_anchor_of(Vector2(0, -152)), "짠!", 16.0, COL_LINE)
			_spawn_spark(_anchor_of(Vector2(-26, -50)))
			_spawn_spark(_anchor_of(Vector2(26, -50)))
	elif st < 1.9:
		# neat little marching steps, pie held perfectly level
		var stp := sin((st - 0.35) * 11.0)
		pose.foot_l.y = -maxf(0.0, stp) * 4.0
		pose.foot_r.y = -maxf(0.0, -stp) * 4.0
		pose.root.y = -absf(stp) * 1.5
		pose.root_rot = stp * 0.03
		pose.prop_rot = -stp * 0.03
		pose.head_rot = stp * 0.03
		pose.scarf_rot = stp * 0.1
	elif st < 3.5:
		var a := _smooth((st - 1.9) / 0.35)
		pose.arm_l = lerpf(hold, -75.0, a)
		pose.prop_off = Vector2(0, -2.0 - 3.0 * a)
		pose.head_off.y = 3.0 * a
		pose.squash = Vector2(1.0 + 0.03 * a, 1.0 - 0.04 * a)
		pose.face = "happy"
		if st > 2.0 and st < 3.4:
			_say("주문하신 파이 나왔습니다!", 0.3)
	elif st < 4.7:
		var t := st - 3.5
		pose.arm_l = -75.0
		pose.prop_off = Vector2(0, -5)
		pose.head_rot = 0.12 * _smooth(t / 0.3)
		pose.blush = 0.8
		if st < 4.6:
			_say("맛있게 드세요~!", 0.3)
		if _once("hearts"):
			_spawn_heart(_anchor_of(Vector2(-28, -130)))
			_spawn_heart(_anchor_of(Vector2(28, -140)))
	elif st < 5.2:
		var g := _smooth((st - 4.7) / 0.5)
		pose.prop_off = Vector2(0, -5)
		pose.prop_scale = 1.0 - g
		pose.arm_l = lerpf(-75.0, 12.0, g)
		if _once("poof"):
			for i in 3:
				_spawn_spark(_anchor_of(Vector2(randf_range(-25, 25), randf_range(-70, -40))))
	else:
		_enter("idle")
		return
	pose.arm_r = -pose.arm_l
	if st > 0.35 and st < 4.7 and fmod(st, 0.35) < d:
		_spawn("steam", _anchor_of(Vector2(randf_range(-10, 10), -50 + pose.prop_off.y)), Vector2(0, -16), 1.2)


## Out of nowhere: a giant rubber stamp, slammed onto the screen.
func _st_stamp(_d: float) -> void:
	var hold := -35.0
	pose.arms_front = true
	pose.prop = "stamp"
	pose.prop_hand = "both"
	pose.blush = 0.5
	pose.arm_l = hold
	if st < 0.35:
		pose.arm_l = lerpf(12.0, hold, _smooth(st / 0.2))
		pose.prop_scale = _ease_out_back(st / 0.35)
		pose.face = "hehe"
		if _once("pop"):
			_spawn_spark(_anchor_of(Vector2(-24, -60)))
	elif st < 0.8:
		# wind up
		var a := _smooth((st - 0.35) / 0.35)
		pose.prop_scale = 1.0 - 0.15 * a
		pose.prop_off = Vector2(0, 3.0 * a)
		pose.squash = Vector2(1.0 + 0.08 * a, 1.0 - 0.1 * a)
		pose.head_off.y = 2.0 * a
		pose.face = "effort"
	elif st < 1.3:
		var g := st - 0.8
		if _once("slam"):
			stamp_t = 0.0
			stamp_pos = Vector2(0, -212)
			stamp_rot = randf_range(-0.09, 0.03)
			_spawn_text(_anchor_of(Vector2(44, -150)), "쾅!", 22.0, COL_STAMP)
			for i in 12:
				var e := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
				if absf(e.x) > absf(e.y):
					e.x = signf(e.x)
				else:
					e.y = signf(e.y)
				var ip := _spawn("ink", stamp_pos + e * Vector2(LOGO_WIDTH * 0.5 + 6.0, 62.0), Vector2.ZERO, STAMP_LIFE - 0.1, randf_range(1.5, 4.0))
				ip.color = COL_STAMP
		# thrust the stamp at the screen
		var k := exp(-g * 9.0)
		pose.prop_scale = 1.0 + 0.9 * k
		pose.prop_off = Vector2(0, -6.0 * k)
		pose.root.y = -sin(minf(g / 0.3, 1.0) * PI) * 8.0
		pose.squash = Vector2(1.0 - 0.06 * k, 1.0 + 0.08 * k)
		pose.face = "shout"
		pose.mouth_open = k
	elif st < 3.4:
		pose.face = "happy" if fmod(st, 1.0) < 0.6 else "hehe"
		pose.blush = 0.8
		pose.look = Vector2(0, -1)
		pose.head_rot = sin(st * 3.0) * 0.05
		if st > 1.6 and _once("shine"):
			for i in 3:
				_spawn_spark(stamp_pos + Vector2(randf_range(-150, 150), randf_range(-50, 50)))
	elif st < 3.8:
		var g := _smooth((st - 3.4) / 0.4)
		pose.prop_scale = 1.0 - g
		pose.arm_l = lerpf(hold, 12.0, g)
	else:
		stamp_pos.x -= char_off.x
		pos.x += char_off.x * pet_scale
		char_off = Vector2.ZERO
		_enter("walk")
		return
	pose.arm_r = -pose.arm_l


# ----------------------------------------------------------------------
# Widgets: keeping Tobi company with the To-Do list and the memo pad
# ----------------------------------------------------------------------

func _active_kind() -> String:
	if widgets == null:
		return ""
	if widget_focus != "" and widgets.is_open(widget_focus):
		return widget_focus
	for k in WIDGET_KINDS:
		if widgets.is_open(k):
			return k
	return ""


func _active_widget() -> Window:
	var kind := _active_kind()
	return widgets.window_of(kind) if kind != "" else null


## Picks what to do once standing next to the active widget. Returns false
## when there is nothing widget-specific to do (Tobi just idles nearby).
func _arrive_widget() -> bool:
	match _active_kind():
		"memo":
			_enter("watch" if t_total - memo_type_t < 2.0 else "sit")
			return true
		"stopwatch":
			if widgets.sw_running:
				_enter("timekeep")
				return true
		"calc":
			if t_total - calc_key_t < 2.0:
				_enter("count")
				return true
	_face_widget()
	return false


## Screen x where Tobi should stand next to the active widget
## (NAN if there is none, or it floats too high to keep him company).
func _widget_target_x() -> float:
	var w := _active_widget()
	if w == null or _widget_too_high():
		return NAN
	var px := pet_scale
	var lo := usable.position.x + 60.0 * px
	var hi := usable.end.x - 60.0 * px
	var left := float(w.position.x) - 55.0 * px
	var right := float(w.position.x + w.size.x) + 55.0 * px
	var tx := left if absf(left - pos.x) <= absf(right - pos.x) else right
	if tx < lo or tx > hi:
		tx = right if tx == left else left
	return clampf(tx, lo, hi)


## The widget's bottom edge is more than about twice Tobi's height above the ground.
func _widget_too_high() -> bool:
	var w := _active_widget()
	return w != null and float(w.position.y + w.size.y) < pos.y - 300.0 * pet_scale


## Asks only once per window position, and at most every 45 seconds.
func _should_sulk() -> bool:
	var key := _active_widget().position
	if key == sulk_key and t_total - sulk_t < 45.0:
		return false
	if t_total - sulk_t < 8.0:
		return false
	sulk_key = key
	sulk_t = t_total
	return true


## Call at the top of companion states: leaves (or sulks) when the widget
## is gone, minimized or out of reach. Returns true if the state changed.
func _lost_widget() -> bool:
	if not is_nan(_widget_target_x()):
		return false
	_enter("sulk" if _active_widget() != null and _widget_too_high() and _should_sulk() else "idle")
	return true


## Turns Tobi toward the active widget; returns how much he has to look up.
func _face_widget() -> float:
	var w := _active_widget()
	if w == null:
		return 0.0
	facing = 1.0 if float(w.position.x) + w.size.x * 0.5 >= pos.x else -1.0
	return -0.8 if float(w.position.y + w.size.y) < pos.y - 150.0 * pet_scale else -0.3


func _toggle_widget(kind: String) -> void:
	widgets.toggle(kind, pos, usable)
	if widgets.is_open(kind):
		widget_focus = kind
		_say(WIDGET_GREETINGS[kind], 1.6)
		if not (kind in ["lines", "home"]) and state in CALM:
			_enter("goto")


func _on_todo_completed(_text: String) -> void:
	widget_focus = "todo"
	if state in ["drag", "fall"]:
		return
	_cleanup_specials()
	_enter("cheer")


func _on_memo_typed() -> void:
	memo_type_t = t_total
	widget_focus = "memo"
	if state in CALM and state != "watch" and state != "goto":
		var tx := _widget_target_x()
		_enter("watch" if absf(tx - pos.x) <= 6.0 * pet_scale else "goto")


func _st_goto(d: float) -> void:
	if _lost_widget():
		return
	var tx := _widget_target_x()
	var dx := tx - pos.x
	if absf(dx) < 3.0:
		pos.x = tx
		if not _arrive_widget():
			_enter("idle")
		return
	facing = signf(dx)
	var step := WALK_SPEED * 1.8 * pet_scale * d
	pos.x += clampf(dx, -step, step)
	_walk_pose(st * 12.0)


## Sitting in front of the memo pad, swinging his feet (and dozing off after a while).
func _st_sit(d: float) -> void:
	if _active_kind() != "memo":
		_enter("idle")
		return
	if _lost_widget():
		return
	var tx := _widget_target_x()
	if absf(tx - pos.x) > 40.0 * pet_scale:
		_enter("goto")
		return
	var up := _face_widget()
	var a := _smooth(st / 0.35)
	var dozing := st > 25.0
	var br := sin(st * 2.0)
	pose.body_off.y = 7.0 * a
	pose.foot_l = Vector2(-5.0 * a, 0)
	pose.foot_r = Vector2(5.0 * a, 0)
	pose.arm_l = 8.0 + br * 2.0
	pose.arm_r = -pose.arm_l
	pose.squash = Vector2(1.0 - br * 0.01, 1.0 + br * 0.015)
	if dozing:
		var z := _smooth((st - 25.0) / 1.0)
		pose.face = "sleep"
		pose.head_rot = 0.14 * z
		pose.nose_bubble = z * (0.5 + 0.5 * sin(st * 1.7))
		if fmod(st, 1.4) < d:
			_spawn_z()
	else:
		pose.foot_l.y = -maxf(0.0, sin(st * 3.0)) * 2.5 * a
		pose.foot_r.y = -maxf(0.0, sin(st * 3.0 + PI)) * 2.5 * a
		pose.look = Vector2(0.8, up)
		pose.head_rot = 0.05 * sin(st * 0.9)
		if fmod(st, 7.0) < d and st > 1.0:
			_spawn_note()


## Peeking at what is being written: tiptoes, leaning in, reading along and nodding.
func _st_watch(d: float) -> void:
	if _active_kind() != "memo":
		_enter("idle")
		return
	if _lost_widget():
		return
	if t_total - memo_type_t > 2.5:
		_enter("sit")
		return
	var up := _face_widget()
	pose.root_rot = 0.06 * facing
	pose.squash = Vector2(0.98, 1.03)
	pose.foot_l.y = -1.5
	pose.foot_r.y = -1.5
	pose.look = Vector2(0.6 + sin(st * 7.0) * 0.3, up)
	pose.head_rot = sin(st * 2.2) * 0.05
	pose.head_off.y = absf(sin(st * 4.5)) * 1.2
	pose.arm_l = 10.0
	pose.arm_r = -150.0 + sin(st * 3.0) * 4.0   # hand on chin, "hmm..."
	pose.arms_front = true
	pose.face = "happy" if fmod(st, 4.0) > 3.2 else "normal"
	pose.blush = 0.45
	if fmod(st, 2.6) < d and st > 0.5:
		var r := randi() % 4
		if r == 3:
			_spawn_note()
		else:
			_spawn_text(_anchor_of(Vector2(30, -150)), ["오~", "흠흠", "?"][r], 13.0, COL_TEXT)


## A To-Do item got done: bounce, bounce, bounce!
func _st_cheer(d: float) -> void:
	if _active_kind() == "todo":
		_face_widget()
	if _once("start"):
		_say(CHEER_LINES[randi() % CHEER_LINES.size()], 1.8)
		for i in 16:
			var c := _spawn("confetti", _anchor_of(Vector2(randf_range(-20, 20), -120)),
				Vector2(randf_range(-110, 110), randf_range(-190, -80)), randf_range(1.0, 1.6), randf_range(1.0, 1.6), 320.0)
			c.color = CONFETTI_COLORS[randi() % CONFETTI_COLORS.size()]
			c.spin = randf_range(-10.0, 10.0)
		_spawn_heart(_anchor_of(Vector2(-30, -140)))
		_spawn_heart(_anchor_of(Vector2(30, -150)))
	var cyc := 0.5
	var k := int(st / cyc)
	if k >= 4:
		_enter("idle")
		return
	var f := fmod(st, cyc) / cyc
	pose.face = "happy"
	pose.blush = 1.0
	pose.arm_l = 150.0 + sin(st * 20.0) * 12.0
	pose.arm_r = -150.0 - sin(st * 20.0 + 1.0) * 12.0
	if f < 0.15:
		var a := f / 0.15
		pose.squash = Vector2(1.0 + 0.12 * a, 1.0 - 0.14 * a)
	else:
		var g := (f - 0.15) / 0.85
		pose.root.y = -sin(g * PI) * 22.0
		pose.squash = Vector2(0.93, 1.09).lerp(Vector2.ONE, g)
		pose.foot_l.y = -2.0
		pose.foot_r.y = -2.0
		pose.scarf_rot = -sin(g * PI) * 0.35
	if f > 0.9 and _once("land%d" % k):
		_dust_burst(_anchor_of(Vector2.ZERO), 2)
		_spawn_spark(_anchor_of(Vector2(randf_range(-40, 40), randf_range(-150, -100))))


func _go_or(near_state: String) -> void:
	var tx := _widget_target_x()
	_enter(near_state if absf(tx - pos.x) <= 6.0 * pet_scale else "goto")


func _on_stopwatch_changed(running: bool) -> void:
	widget_focus = "stopwatch"
	if state in ["drag", "fall"]:
		return
	if running:
		sw_last_min = int(widgets.sw_elapsed / 60.0)
		_say("시작!", 1.0)
		if state in CALM:
			_go_or("timekeep")
	elif widgets.sw_elapsed > 0.0:
		_cleanup_specials()
		_enter("record")


func _on_stopwatch_lap(number: int, time: float) -> void:
	widget_focus = "stopwatch"
	if state in CALM or state == "timekeep":
		_say("기록 %d! %s" % [number, widgets.format_time(time)], 1.6)
		_spawn_spark(_anchor_of(Vector2(30, -60)))


func _on_stopwatch_reset() -> void:
	widget_focus = "stopwatch"
	sw_last_min = 0
	if state in CALM:
		_say("다시 시작!", 1.2)
		if state == "timekeep":
			_enter("idle")


func _on_calc_key() -> void:
	widget_focus = "calc"
	calc_key_t = t_total
	calc_keys += 1
	if state in CALM and state != "count" and state != "goto":
		_go_or("count")


func _on_calc_result(value: float, error: bool) -> void:
	widget_focus = "calc"
	if state in ["drag", "fall"]:
		return
	_cleanup_specials()
	if error:
		_say("어지러워요…", 2.0)
		_enter("dizzy")
	else:
		calc_value = value
		_enter("coins")


## Stopwatch running: pocket watch in hand, tick-tock head and a tapping foot.
func _st_timekeep(d: float) -> void:
	if _active_kind() != "stopwatch" or not widgets.sw_running:
		_enter("idle")
		return
	if _lost_widget():
		return
	if absf(_widget_target_x() - pos.x) > 40.0 * pet_scale:
		_enter("goto")
		return
	_face_widget()
	var sec := widgets.sw_elapsed
	var tick := exp(-fmod(sec, 1.0) * 12.0)
	var side_f := 1.0 if int(sec) % 2 == 0 else -1.0
	pose.arms_front = true
	pose.prop = "pocketwatch"
	pose.arm_r = 35.0 + tick * 3.0
	pose.arm_l = 12.0 + sin(st * 2.0) * 3.0
	pose.look = Vector2(0.35, 0.7)
	pose.head_rot = side_f * 0.05 * (1.0 - tick * 0.5)
	pose.foot_l.y = -tick * 3.0
	pose.squash = Vector2(1.0 + tick * 0.02, 1.0 - tick * 0.025)
	pose.scarf_rot = side_f * 0.05
	var m := int(sec / 60.0)
	if m > sw_last_min:
		sw_last_min = m
		_say("%d분 지났어요!" % m, 2.0)
		_spawn_spark(_anchor_of(Vector2(30, -60)))
	elif fmod(st, 9.0) < d and st > 2.0 and bubble_left <= 0.0:
		_say(TICK_LINES[randi() % TICK_LINES.size()], 1.6)


## Stopwatch stopped: holds the watch up high and announces the time.
func _st_record(_d: float) -> void:
	if _once("say"):
		_say("기록 %s!" % widgets.format_time(widgets.sw_elapsed), 2.4)
		for i in 3:
			_spawn_spark(_anchor_of(Vector2(randf_range(-40, 40), randf_range(-160, -110))))
		_spawn_heart(_anchor_of(Vector2(-30, -140)))
	var a := _smooth(st / 0.3)
	pose.arms_front = true
	pose.prop = "pocketwatch"
	pose.arm_r = lerpf(35.0, -150.0, a)
	pose.arm_l = 12.0 + 20.0 * a
	pose.face = "happy"
	pose.blush = 0.8
	pose.look = Vector2(0.4, -0.6)
	if st < 0.8:
		pose.root.y = -absf(sin(st / 0.4 * PI)) * 10.0
	if st > 2.4:
		_enter("idle")


## Calculator in use: counting on his fingers along with every key press.
func _st_count(d: float) -> void:
	if _active_kind() != "calc" or t_total - calc_key_t > 2.5:
		_enter("idle")
		return
	if _lost_widget():
		return
	if absf(_widget_target_x() - pos.x) > 40.0 * pet_scale:
		_enter("goto")
		return
	var up := _face_widget()
	var k := exp(-(t_total - calc_key_t) * 8.0)
	pose.look = Vector2(0.7, up)
	if calc_keys % 2 == 0:
		pose.arm_l = 12.0 + 70.0 * k
	else:
		pose.arm_r = -12.0 - 70.0 * k
	pose.head_off.y = k * 1.5
	pose.head_rot = sin(st * 1.5) * 0.04
	pose.squash = Vector2(1.0 + k * 0.02, 1.0 - k * 0.03)
	pose.face = "effort" if calc_keys % 9 > 6 else "normal"
	pose.blush = 0.4
	if fmod(st, 3.0) < d and st > 0.8:
		_spawn_text(_anchor_of(Vector2(30, -150)), COUNT_LINES[randi() % COUNT_LINES.size()], 13.0, COL_TEXT)


## "=" pressed: the answer rains down as coins.
func _st_coins(_d: float) -> void:
	if _once("start"):
		var line: String = COIN_LINES[randi() % COIN_LINES.size()]
		if absf(calc_value) >= 1_000_000.0:
			line = "우와, 부자예요!"
		elif randf() < 0.35:
			line = "답은 %s!" % widgets.format_number(calc_value)
		_say(line, 2.0)
		_spawn_text(_anchor_of(Vector2(-34, -150)), "짤랑!", 14.0, Color("#c8921e"))
		for i in 10:
			var c := _spawn("coin", _anchor_of(Vector2(randf_range(-45, 45), randf_range(-190, -150))),
				Vector2(randf_range(-20, 20), randf_range(-60, 0)), 1.4, 1.0, 520.0)
			c.spin = randf_range(6.0, 12.0)
	pose.face = "happy"
	pose.blush = 0.8
	pose.arm_l = 130.0 + sin(st * 14.0) * 10.0
	pose.arm_r = -130.0 - sin(st * 14.0 + 1.0) * 10.0
	pose.look.y = -0.8
	if st < 0.5:
		pose.root.y = -sin(st / 0.5 * PI) * 12.0
	if st > 2.0:
		_enter("idle")


## Hover with a going-home time set: checks the pocket watch, tells how long
## until home time, then how many days you have been together.
func _st_hometime(_d: float) -> void:
	var left := _home_minutes_left()
	pose.arms_front = true
	pose.prop = "pocketwatch"
	pose.prop_scale = _ease_out_back(st / 0.3)
	pose.arm_r = lerpf(-12.0, 35.0, _smooth(st / 0.3))
	pose.blush = 0.5
	if st < 0.9:
		pose.look = Vector2(0.35, 0.7)
		pose.head_rot = 0.06
	elif left <= 0:
		# time to go: waves goodbye with the other hand
		pose.face = "happy"
		pose.arm_l = 150.0 + sin(st * 14.0) * 20.0
	elif left <= 60:
		# almost there: little happy hops
		pose.face = "happy"
		pose.root.y = -absf(sin((st - 0.9) * 7.0)) * 6.0
		pose.arm_l = 60.0
	else:
		pose.face = "hehe"
		pose.head_rot = sin(st * 3.0) * 0.04
	if st > 0.5 and _once("home"):
		_say(_home_text(), 2.4)
	if st > 2.9:
		_say(_together_text(), 2.5)
		_enter("idle")


## The widget floats way up high: "Am I not allowed to look?"
func _st_sulk(_d: float) -> void:
	if _active_widget() != null:
		_face_widget()
	var a := _smooth(st / 0.4)
	pose.face = "sad"
	pose.blush = 0.6
	pose.look = Vector2(0.5, -1.0)
	pose.head_rot = 0.1 * a + sin(st * 1.3) * 0.02
	pose.squash = Vector2(1.0 + 0.02 * a, 1.0 - 0.03 * a)
	# fidgeting hands in front, toe scuffing the floor
	pose.arms_front = true
	pose.arm_l = lerpf(12.0, -28.0, a) + sin(st * 5.0) * 4.0
	pose.arm_r = lerpf(-12.0, 28.0, a) - sin(st * 5.0 + 1.0) * 4.0
	pose.foot_r = Vector2(sin(st * 3.0) * 2.5 * a, -absf(sin(st * 3.0)) * 1.5 * a)
	if st > 0.3 and _once("ask"):
		_say("제가 보면 안되는 거예요?", 2.6)
	if st > 3.0 and _once("sigh"):
		_spawn_text(_anchor_of(Vector2(30, -150)), "…", 14.0, COL_TEXT)
	if st > 3.6:
		_enter("idle")


## Long-press launcher: Tobi holds up the widget buttons.
func _st_offer(_d: float) -> void:
	var a := _smooth(st / 0.25)
	pose.arm_l = lerpf(12.0, 140.0, a) + sin(st * 6.0) * 5.0
	pose.arm_r = -pose.arm_l
	pose.face = "happy"
	pose.blush = 0.6
	pose.look.y = -0.8
	if launcher_t > LAUNCHER_LIFE:
		_enter("idle")


func _open_launcher() -> void:
	pressing = false
	launcher_t = 0.0
	bubble_left = 0.0
	launcher_off = char_off
	_spawn_spark(_anchor_of(Vector2(0, -180)))
	if state in CALM:
		_enter("offer")


func _launcher_pos(i: int) -> Vector2:
	var x := -102.0 + i * 68.0
	# sits above the speech-bubble area so the two never overlap
	return launcher_off + Vector2(x, -250.0 + absf(x) * 0.06)


func _hit_launcher(local_px: Vector2) -> int:
	if launcher_t > LAUNCHER_LIFE:
		return -1
	for i in WIDGET_LABELS.size():
		if local_px.distance_to(view_xf * _launcher_pos(i)) < 28.0 * pet_scale:
			return i
	return -1


func _st_sleep(d: float) -> void:
	var a := _smooth(st / 0.8)
	var br := sin(st * 1.7)
	pose.squash = Vector2(1.0 + 0.03 * a + br * 0.01, 1.0 - 0.06 * a - br * 0.012)
	pose.head_rot = 0.16 * a + br * 0.015
	pose.head_off.y = 2.0 * a
	pose.arm_l = 6.0
	pose.arm_r = -6.0
	pose.face = "sleep"
	pose.blush = 0.45
	pose.nose_bubble = a * (0.5 + 0.5 * br)
	if st > 0.8 and fmod(st, 1.3) < d:
		_spawn_z()
	if st > state_dur:
		_enter("wake")


func _st_wake(_d: float) -> void:
	if st < 0.9:
		var g := sin(st / 0.9 * PI)
		pose.face = "yawn"
		pose.mouth_open = g
		pose.arm_l = lerpf(6.0, 165.0, g)
		pose.arm_r = -pose.arm_l
		pose.squash = Vector2(1.0 - 0.04 * g, 1.0 + 0.06 * g)
	else:
		_breathe()
	if st > 1.4:
		_enter("idle")


func _st_poke(_d: float) -> void:
	if _once("bang"):
		_spawn_text(_anchor_of(Vector2(26, -152)), "!", 18.0, COL_LINE)
	if st < 0.1:
		var a := st / 0.1
		pose.squash = Vector2(1.0 + 0.15 * a, 1.0 - 0.18 * a)
		pose.face = "surprised"
	elif st < 0.4:
		var g := (st - 0.1) / 0.3
		pose.root.y = -sin(g * PI) * 10.0
		pose.squash = Vector2(0.92, 1.1).lerp(Vector2.ONE, g)
		pose.face = "surprised"
		pose.arm_l = 60.0
		pose.arm_r = -60.0
	else:
		var g := st - 0.4
		pose.face = "happy"
		pose.blush = 0.8
		pose.root_rot = sin(g * 22.0) * 0.06 * exp(-g * 2.5)
		pose.arm_l = 25.0
		pose.arm_r = -25.0
		if _once("heart"):
			_spawn_heart(_anchor_of(Vector2(-28, -130)))
	if st > 1.2:
		_enter("idle")


func _st_pout(_d: float) -> void:
	pose.face = "pout"
	pose.blush = 1.0
	if _once("anger"):
		_spawn_anger()
		_say("흥!", 1.2)
	var k := sin(st * 18.0)
	pose.foot_l.y = -maxf(0.0, k) * 4.0
	pose.foot_r.y = -maxf(0.0, -k) * 4.0
	pose.arm_l = 30.0 + absf(k) * 10.0
	pose.arm_r = -pose.arm_l
	pose.squash = Vector2(1.03, 0.97)
	pose.head_rot = sin(st * 3.0) * 0.05
	pose.look.x = -0.6
	if st > 2.4:
		_enter("idle")


func _st_petted(d: float) -> void:
	pose.face = "happy"
	pose.blush = 1.0
	pose.head_rot = sin(st * 4.0) * 0.1
	pose.squash = Vector2(1.0 - sin(st * 8.0) * 0.01, 1.0 + sin(st * 8.0) * 0.015)
	pose.arm_l = 20.0
	pose.arm_r = -20.0
	if fmod(st, 0.35) < d:
		_spawn_heart(_anchor_of(Vector2(randf_range(-30, 30), -140)))
	if _once("hehe"):
		_say("헤헤…", 1.2)
	if t_total - last_rub > 0.8 and st > 1.0:
		_enter("idle")


func _st_drag(_d: float) -> void:
	var m := Vector2(DisplayServer.mouse_get_position())
	pos = m - grab * pet_scale
	pose.root_rot = swing
	pose.rot_pivot = grab
	pose.squash = Vector2(0.96, 1.05)
	var k := sin(st * 16.0)
	pose.foot_l.y = -maxf(0.0, k) * 5.0
	pose.foot_r.y = -maxf(0.0, -k) * 5.0
	pose.arm_l = 50.0 + sin(st * 13.0) * 25.0
	pose.arm_r = -50.0 - sin(st * 13.0 + 1.3) * 25.0
	pose.scarf_rot = -swing * 0.8 + sin(st * 6.0) * 0.1
	pose.face = "surprised" if absf(last_mouse_vel.x) > 900.0 * pet_scale else "worried"
	pose.blush = 0.5
	if st > 0.3 and _once("sweat"):
		_spawn_sweat()


func _st_fall(d: float) -> void:
	var px := pet_scale
	vel.y += GRAVITY * px * d
	pos += vel * d
	max_fall_speed = maxf(max_fall_speed, vel.length())
	var left := usable.position.x + 50.0 * px
	var right := usable.end.x - 50.0 * px
	if pos.x < left:
		pos.x = left
		vel.x = absf(vel.x) * 0.5
	elif pos.x > right:
		pos.x = right
		vel.x = -absf(vel.x) * 0.5
	var top := usable.position.y + 150.0 * px
	if pos.y < top and vel.y < 0.0:
		pos.y = top
		vel.y = absf(vel.y) * 0.3
	var ground := float(usable.end.y)
	if pos.y >= ground:
		pos.y = ground
		if vel.y > 1300.0 * px:
			vel.y = -vel.y * 0.35
			vel.x *= 0.7
			_dust_burst(Vector2.ZERO, 5)
		else:
			_dust_burst(Vector2.ZERO, 4)
			if max_fall_speed > 2300.0 * px:
				_enter("dizzy")
			else:
				_enter("land")
			return

	swing = lerpf(swing, clampf(vel.x / (2600.0 * px), -0.5, 0.5), 1.0 - exp(-6.0 * d))
	pose.root_rot = swing
	pose.rot_pivot = Vector2(0, -60)
	pose.face = "surprised"
	pose.arm_l = 140.0 + sin(st * 20.0) * 20.0
	pose.arm_r = -140.0 - sin(st * 20.0 + 1.0) * 20.0
	var k := sin(st * 18.0)
	pose.foot_l.y = -maxf(0.0, k) * 4.0
	pose.foot_r.y = -maxf(0.0, -k) * 4.0
	pose.squash = Vector2(0.94, 1.08)
	pose.scarf_rot = sin(st * 10.0) * 0.2


func _st_land(_d: float) -> void:
	var a := exp(-st * 9.0) * cos(st * 28.0)
	pose.squash = Vector2(1.0 + 0.2 * a, 1.0 - 0.22 * a)
	pose.arm_l = 12.0 + 30.0 * absf(a)
	pose.arm_r = -pose.arm_l
	if st > 0.45:
		if greet_after_land:
			greet_after_land = false
			_say("안녕하세요!", 2.2)
			_enter("wave")
		else:
			_enter("idle")


func _st_dizzy(_d: float) -> void:
	var fade := 1.0 - st / 2.4
	pose.face = "dizzy"
	pose.dizzy = true
	pose.root_rot = sin(st * 5.0) * 0.12 * fade
	pose.head_rot = sin(st * 5.0 + 1.0) * 0.1 * fade
	pose.squash = Vector2(1.03, 0.97)
	pose.arm_l = 20.0 + sin(st * 5.0) * 8.0
	pose.arm_r = -20.0 + sin(st * 5.0) * 8.0
	if st > 2.4:
		_enter("idle")


# ======================================================================
# Input
# ======================================================================

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var btn := _hit_launcher(mb.position)
				if btn >= 0:
					launcher_t = 99.0
					_toggle_widget(["todo", "memo", "stopwatch", "calc"][btn])
					return
				if launcher_t < LAUNCHER_LIFE:
					launcher_t = 99.0
				if not _hit_char(mb.position):
					return
				if mb.double_click:
					pressing = false
					if not walk_only and (state in PETTABLE or state in ["poke", "pout"]):
						_start_action("hop")
					return
				pressing = true
				press_time = t_total
				press_screen = Vector2(DisplayServer.mouse_get_position())
			else:
				if dragging:
					_end_drag()
				elif pressing:
					_on_click()
				pressing = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_open_menu()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.button_mask == 0 and state in PETTABLE and _hit_head(mm.position):
			rub += mm.relative.length() / pet_scale
			last_rub = t_total
			if state != "petted" and rub > 240.0:
				_enter("petted")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and dragging:
		_end_drag()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		_save_settings()
		if widgets:
			widgets.save()


func _on_widget_focused(kind: String) -> void:
	if not (kind in ["lines", "home"]):
		widget_focus = kind


## Says a freshly taught line right away, so the user sees it took.
func _on_line_added(text: String) -> void:
	_say(_wrap(text), 2.6)
	_spawn_spark(_anchor_of(Vector2(randf_range(-30, 30), -150)))
	if state in CALM and not walk_only:
		_enter("wave")
	line_timer = randf_range(35.0, 70.0)


func _on_home_saved(enabled: bool, hour: int, minute: int) -> void:
	if enabled:
		_say("%d시 %02d분에 집에 가는 거죠?\n기억할게요!" % [hour, minute], 2.6)
	else:
		_say("귀가 알림을 껐어요", 1.8)
	_spawn_heart(_anchor_of(Vector2(-28, -140)))


func _on_widget_closed(kind: String) -> void:
	if kind == "lines":
		line_timer = 1.5   # try out a freshly taught line right away


## Every now and then Tobi says one of the lines the user taught him.
func _update_custom_lines(d: float) -> void:
	line_timer -= d
	if line_timer > 0.0:
		return
	line_timer = randf_range(35.0, 70.0)
	if not (state in ["idle", "walk", "sit", "look"]) or bubble_left > 0.0:
		line_timer = 5.0
		return
	var lines := widgets.custom_lines()
	if lines.size() > 0:
		_say(_wrap(lines[randi() % lines.size()]), 3.0)


## Breaks a long line into rows of about `width` characters (on spaces when possible).
func _wrap(text: String, width := 16) -> String:
	var rows := PackedStringArray()
	var row := ""
	for word in text.split(" ", false):
		while word.length() > width:
			if not row.is_empty():
				rows.append(row)
				row = ""
			rows.append(word.left(width))
			word = word.substr(width)
		if row.is_empty():
			row = word
		elif row.length() + 1 + word.length() <= width:
			row += " " + word
		else:
			rows.append(row)
			row = word
	if not row.is_empty():
		rows.append(row)
	return "\n".join(rows)


## Resting the mouse on Tobi tells how long you have been together.
## It shows once per hover; move away and come back to see it again.
func _update_hover(d: float) -> void:
	var local := Vector2(DisplayServer.mouse_get_position() - get_window().position)
	if pressing or dragging or state in ["drag", "fall"] or not _hit_char(local):
		hover_t = 0.0
		hover_shown = false
		return
	hover_t += d
	if hover_t > 0.35 and not hover_shown and bubble_left <= 0.0 and launcher_t > LAUNCHER_LIFE:
		hover_shown = true
		if widgets.home_enabled and state in CALM:
			_enter("hometime")   # going-home countdown first, then the days together
		else:
			_say(_together_text(), 2.5)


## Day 1 is the day Tobi first arrived (by the computer's calendar).
func _together_text() -> String:
	var start := Time.get_unix_time_from_datetime_string(first_date)
	var today := Time.get_unix_time_from_datetime_string(Time.get_date_string_from_system())
	var days := int(round((today - start) / 86400.0)) + 1
	if days <= 1:
		return "오늘은 토비가 처음 온 날이에요ㅎㅎ"
	return "토비와 함께한 지 %d일째!" % days


func _home_minutes_left() -> int:
	var now := Time.get_datetime_dict_from_system()
	return widgets.home_h * 60 + widgets.home_m - (int(now["hour"]) * 60 + int(now["minute"]))


func _home_text() -> String:
	var left := _home_minutes_left()
	if left <= 0:
		return "집에 갈 시간이에요! 어서 가요~"
	if left < 60:
		return "집에 가려면 %d분 남았어요!" % left
	return "집에 가려면 %d시간 %d분 남았어요!" % [left / 60, left % 60]


func _poll_mouse(d: float) -> void:
	var m := Vector2(DisplayServer.mouse_get_position())
	var mv := (m - last_mouse) / maxf(d, 0.001)
	if pressing and not dragging and m.distance_to(press_screen) > 6.0:
		_begin_drag(m)
	elif pressing and not dragging and t_total - press_time > LONG_PRESS:
		_open_launcher()
	if dragging:
		mouse_hist.append([t_total, m])
		while mouse_hist.size() > 2 and t_total - float(mouse_hist[0][0]) > 0.1:
			mouse_hist.pop_front()
		swing_vel += (mv.x - last_mouse_vel.x) * 0.0014 / pet_scale
		swing_vel += (-swing * 38.0 - swing_vel * 4.5) * d
		swing = clampf(swing + swing_vel * d, -1.1, 1.1)
	last_mouse_vel = mv
	last_mouse = m


func _begin_drag(m: Vector2) -> void:
	_cleanup_specials()
	dragging = true
	pressing = false
	grab = (m - pos) / pet_scale
	grab.x = clampf(grab.x, -40.0, 40.0)
	grab.y = clampf(grab.y, -130.0, -50.0)
	swing = 0.0
	swing_vel = 0.0
	mouse_hist.clear()
	_enter("drag")


func _end_drag() -> void:
	dragging = false
	var v := Vector2.ZERO
	if mouse_hist.size() >= 2:
		var a: Array = mouse_hist[0]
		var b: Array = mouse_hist[mouse_hist.size() - 1]
		var dt := float(b[0]) - float(a[0])
		if dt > 0.005:
			v = ((b[1] as Vector2) - (a[1] as Vector2)) / dt
	vel = v.limit_length(3200.0 * pet_scale)
	max_fall_speed = 0.0
	greet_after_land = false
	_enter("fall")


func _on_click() -> void:
	if walk_only and state in CALM:
		_spawn_heart(_anchor_of(Vector2(randf_range(-20, 20), -140)))
		return
	match state:
		"sleep":
			_say("앗, 깜짝이야!", 1.2)
			_enter("poke")
		"box":
			_spawn_heart(_anchor_of(Vector2(randf_range(-20, 20), -140)))
			# while shouting, each click switches to a different line and keeps him going
			if st > 1.25 and st < stomp_end:
				box_line = (box_line + 1 + randi() % (BOX_LINES.size() - 1)) % BOX_LINES.size()
				stomp_end = maxf(stomp_end, st + 2.5)
		"wig", "drink", "pie", "stamp", "cheer", "fall", "drag", "land", "dizzy":
			_spawn_heart(_anchor_of(Vector2(randf_range(-20, 20), -140)))
		_:
			poke_times.append(t_total)
			while poke_times.size() > 0 and t_total - poke_times[0] > 2.5:
				poke_times.remove_at(0)
			if poke_times.size() >= 4:
				poke_times.clear()
				_enter("pout")
			else:
				_enter("poke")


func _to_char_units(local_px: Vector2) -> Vector2:
	return (local_px - FEET * pet_scale) / pet_scale - char_off - pose.root


func _hit_head(local_px: Vector2) -> bool:
	var u := _to_char_units(local_px)
	return pow(u.x / 50.0, 2.0) + pow((u.y + 92.0) / 46.0, 2.0) <= 1.0


func _hit_char(local_px: Vector2) -> bool:
	return _hit_head(local_px) or Rect2(-32, -62, 64, 64).has_point(_to_char_units(local_px))


# ======================================================================
# Window
# ======================================================================

func _apply_window() -> void:
	var w := get_window()
	var p := Vector2i((pos - FEET * pet_scale).round())
	if w.position != p:
		w.position = p


## Only the area around visible things catches the mouse; the rest of the
## window lets clicks through to the desktop. On Windows this region also
## clips drawing, so it must cover everything we draw.
func _update_passthrough() -> void:
	if state in ["drag", "fall"]:
		if not region_full:
			DisplayServer.window_set_mouse_passthrough(PackedVector2Array())
			region_full = true
			last_region = Rect2i()
		return

	var r := Rect2(char_off + pose.root + Vector2(-64, -160), Vector2(128, 168))
	if box_visible:
		r = r.merge(Rect2(-44, -48, 88, 52))
	if launcher_t < LAUNCHER_LIFE:
		r = r.merge(Rect2(LAUNCHER_CARD.position + launcher_off, LAUNCHER_CARD.size).grow(8.0))
	if stamp_t < STAMP_LIFE:
		r = r.merge(Rect2(stamp_pos - Vector2(LOGO_WIDTH * 0.7, 80), Vector2(LOGO_WIDTH * 1.4, 160)))
	if not wig_attached:
		var wc := char_off + pose.root + Vector2(facing * wig_c.x, wig_c.y)
		r = r.merge(Rect2(wc - Vector2(58, 50), Vector2(116, 100)))
	for p: Particle in particles:
		r = r.merge(Rect2(p.pos - Vector2(16, 16), Vector2(32, 32)))
	var pr := Rect2(view_xf * r.position, r.size * pet_scale)
	if bubble_left > 0.0 and bubble_rect.size != Vector2.ZERO:
		pr = pr.merge(bubble_rect)
	pr = pr.intersection(Rect2(Vector2.ZERO, Vector2(get_window().size)))
	if pr.size.x <= 0.0 or pr.size.y <= 0.0:
		return
	var a := Vector2i(floori(pr.position.x / 4.0) * 4, floori(pr.position.y / 4.0) * 4)
	var b := Vector2i(ceili(pr.end.x / 4.0) * 4, ceili(pr.end.y / 4.0) * 4)
	var ri := Rect2i(a, b - a)
	if ri != last_region:
		last_region = ri
		region_full = false
		DisplayServer.window_set_mouse_passthrough(PackedVector2Array([
			Vector2(a.x, a.y), Vector2(b.x, a.y), Vector2(b.x, b.y), Vector2(a.x, b.y)]))


# ======================================================================
# Effects
# ======================================================================

func _update_blink(d: float) -> void:
	blink_timer -= d
	if blink_timer <= 0.0:
		blinking = 0.13
		blink_timer = randf_range(1.8, 4.5)
	blinking = maxf(0.0, blinking - d)


func _update_box(d: float) -> void:
	box_sq = lerpf(box_sq, 1.0, 1.0 - exp(-14.0 * d))
	if box_closing:
		box_scale -= d * 5.0
		if box_scale <= 0.0:
			box_scale = 0.0
			box_visible = false
			box_closing = false


func _update_particles(d: float) -> void:
	for p: Particle in particles:
		p.life -= d
		p.vel.y += p.grav * d
		p.pos += p.vel * d
		p.rot += p.spin * d
	for i in range(particles.size() - 1, -1, -1):
		if particles[i].life <= 0.0:
			particles.remove_at(i)
	while particles.size() > 60:
		particles.remove_at(0)


func _say(text: String, dur: float) -> void:
	if text != bubble_text or bubble_left <= 0.0:
		bubble_t = 0.0
	bubble_text = text
	bubble_left = dur


func _anchor_of(v: Vector2) -> Vector2:
	return char_off + pose.root + Vector2(facing * v.x, v.y)


func _spawn(kind: String, at: Vector2, v: Vector2, life: float, size := 1.0, grav := 0.0) -> Particle:
	var p := Particle.new()
	p.kind = kind
	p.pos = at
	p.vel = v
	p.life = life
	p.max_life = life
	p.size = size
	p.grav = grav
	particles.append(p)
	return p


func _spawn_heart(at: Vector2) -> void:
	_spawn("heart", at, Vector2(randf_range(-12, 12), -45), 1.3, randf_range(0.8, 1.15))


func _spawn_spark(at: Vector2) -> void:
	var p := _spawn("spark", at, Vector2.ZERO, 0.6, randf_range(0.8, 1.3))
	p.spin = randf_range(-3.0, 3.0)


func _dust_burst(at: Vector2, n: int) -> void:
	for i in n:
		_spawn("dust", at + Vector2(randf_range(-14, 14), -2),
			Vector2(randf_range(-40, 40), randf_range(-25, -5)), randf_range(0.35, 0.6), randf_range(3.0, 5.5))


func _spawn_text(at: Vector2, text: String, size_u: float, col: Color) -> void:
	var p := _spawn("text", at, Vector2(0, -18), 0.9, size_u)
	p.text = text
	p.color = col


func _spawn_z() -> void:
	var p := _spawn("z", _anchor_of(Vector2(24, -128)), Vector2(14, -22), 1.8, 11.0)
	p.text = "Z"
	p.color = COL_TEXT


func _spawn_note() -> void:
	var p := _spawn("note", _anchor_of(Vector2(28, -120)), Vector2(10, -30), 1.4)
	p.color = NOTE_COLORS[randi() % NOTE_COLORS.size()]


func _spawn_sweat() -> void:
	_spawn("sweat", _anchor_of(Vector2(34, -118)), Vector2(4, 12), 0.9)


func _spawn_anger() -> void:
	_spawn("anger", _anchor_of(Vector2(32, -128)), Vector2.ZERO, 1.6)


# ======================================================================
# Drawing
# ======================================================================

func _draw() -> void:
	_draw_stamp()
	if box_visible and box_scale > 0.01:
		_part("box", view_xf * Transform2D(0.0, Vector2(box_scale * (2.0 - box_sq), box_scale * box_sq), 0.0, Vector2.ZERO))
	_draw_char()
	_draw_particles()
	_draw_launcher()
	_draw_bubble()


func _draw_launcher() -> void:
	if launcher_t > LAUNCHER_LIFE:
		return
	var fade := clampf((LAUNCHER_LIFE - launcher_t) / 0.3, 0.0, 1.0)
	# backing card: roomy padding behind the buttons
	var card_k := _smooth(launcher_t / 0.2) * fade
	if card_k > 0.02:
		var card := Rect2(LAUNCHER_CARD.position + launcher_off, LAUNCHER_CARD.size)
		var center := card.get_center()
		card = Rect2(center - card.size * 0.5 * card_k, card.size * card_k)
		launcher_style.bg_color = Color(1.0, 0.973, 0.925, 0.94 * fade)
		launcher_style.border_color = Color(COL_OUTLINE, fade)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		launcher_style.draw(get_canvas_item(), Rect2(view_xf * card.position, card.size * pet_scale))
	for i in WIDGET_LABELS.size():
		var k := _ease_out_back((launcher_t - i * 0.07) / 0.25) * fade
		if k <= 0.05:
			continue
		var c := _launcher_pos(i)
		draw_set_transform_matrix(view_xf * Transform2D(0.0, Vector2(k, k) * LAUNCHER_ZOOM, 0.0, c))
		_ell(Vector2(0, 1.5), 17.0, 17.0, Color(0, 0, 0, 0.12))
		_ell(Vector2.ZERO, 17.0, 17.0, Color("#fff8ec"))
		_arc(Vector2.ZERO, 17.0, 0.0, TAU, COL_OUTLINE, 1.6)
		match i:
			0:
				for j in 3:
					var y := -6.0 + j * 6.0
					_polyline(PackedVector2Array([Vector2(-9, y), Vector2(-7, y + 2), Vector2(-3.5, y - 2.5)]), Color("#5aa86a"), 1.6)
					_line(Vector2(0, y), Vector2(9, y), COL_OUTLINE, 1.6)
			1:
				_ell(Vector2(-1, 0), 7.0, 9.0, Color.WHITE)
				_arc(Vector2(-1, 0), 7.5, 0.0, TAU, COL_OUTLINE, 0.8)
				for j in 3:
					_line(Vector2(-5, -4.0 + j * 4.0), Vector2(3, -4.0 + j * 4.0), Color("#c9b79c"), 1.0)
				_line(Vector2(9, -9), Vector2(2, 3), COL_LINE, 2.6)
				_line(Vector2(2, 3), Vector2(1, 5), COL_OUTLINE, 1.4)
			2:
				_line(Vector2(0, -12), Vector2(0, -9), COL_OUTLINE, 2.4)
				_ell(Vector2(0, 1), 9.0, 9.0, Color("#eab648"))
				_ell(Vector2(0, 1), 7.0, 7.0, Color.WHITE)
				_line(Vector2(0, 1), Vector2(0, -4), COL_OUTLINE, 1.4)
				_line(Vector2(0, 1), Vector2(3.5, 3), COL_ANGER, 1.2)
			3:
				draw_colored_polygon(PackedVector2Array([Vector2(-8, -10), Vector2(8, -10), Vector2(8, 10), Vector2(-8, 10)]), Color("#5a6f9a"))
				draw_colored_polygon(PackedVector2Array([Vector2(-6, -8), Vector2(6, -8), Vector2(6, -3), Vector2(-6, -3)]), Color("#d8f0d8"))
				for j in 6:
					var bx := -4.0 + (j % 3) * 4.0
					var by := 1.0 + int(j / 3.0) * 4.5
					_ell(Vector2(bx, by), 1.3, 1.3, Color("#ffd65a") if j == 5 else Color.WHITE)
		_text_px(c + Vector2(0, 17.0 * LAUNCHER_ZOOM + 12.0), WIDGET_LABELS[i], 14.0, COL_OUTLINE, Color(1, 1, 1, 0.95))


func _draw_stamp() -> void:
	if stamp_t >= STAMP_LIFE or logo_tex == null:
		return
	var a := clampf((STAMP_LIFE - stamp_t) / 0.6, 0.0, 1.0) * clampf(stamp_t / 0.06, 0.0, 1.0)
	var sc := lerpf(1.35, 1.0, _smooth(stamp_t / 0.12))
	var shake := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 5.0 * exp(-stamp_t * 10.0)
	var k := LOGO_WIDTH / float(logo_tex.get_width()) * sc
	draw_set_transform_matrix(view_xf * Transform2D(stamp_rot, stamp_pos + shake) * Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO))
	draw_texture(logo_tex, -logo_tex.get_size() * 0.5, Color(1, 1, 1, a))


func _part(part_name: String, xf: Transform2D, flip := false) -> void:
	var k := 1.0 / PartData.PX_PER_UNIT
	draw_set_transform_matrix(xf * Transform2D(0.0, Vector2(-k if flip else k, k), 0.0, Vector2.ZERO))
	var t: Texture2D = tex[part_name]
	var pivot: Vector2 = PartData.PIVOTS[part_name]
	draw_texture(t, -pivot)


func _draw_char() -> void:
	var p := pose
	var ct := view_xf * Transform2D(0.0, char_off + p.root)
	ct = ct * Transform2D(0.0, p.rot_pivot) * Transform2D(p.root_rot, Vector2.ZERO) * Transform2D(0.0, -p.rot_pivot)
	ct = ct * Transform2D(0.0, Vector2(facing * p.squash.x, p.squash.y), 0.0, Vector2.ZERO)
	var bt := ct * Transform2D(p.body_rot, Vector2(0, -6) + p.body_off)
	var ht := bt * Transform2D(p.head_rot, Vector2(0, -42) + p.head_off)
	var al := bt * Transform2D(deg_to_rad(p.arm_l), Vector2(-23, -38))
	var ar := bt * Transform2D(deg_to_rad(p.arm_r), Vector2(23, -38))

	_part("foot", ct * Transform2D(0.0, Vector2(-11, 0) + p.foot_l))
	_part("foot", ct * Transform2D(0.0, Vector2(11, 0) + p.foot_r), true)
	if not p.arms_front:
		_part("arm", al)
		_part("arm", ar, true)
	_part("body", bt)
	_part("scarf_tail", bt * Transform2D(p.scarf_rot, Vector2(12, -40)))
	_part("head", ht)
	draw_set_transform_matrix(ht)
	if not wig_attached:
		_draw_bald()
	_draw_face(p)
	if wig_attached:
		_part("wig", ht * Transform2D(wig_rot, Vector2(0, -70) + wig_off) * Transform2D(0.0, Vector2(0, 70)))
	_part("scarf_wrap", bt * Transform2D(0.0, Vector2(0, -42)))
	# a one-hand prop sits under the gripping hand; a two-hand prop rests on top of both hands
	if p.prop_hand != "both":
		_draw_prop(p, bt)
	if p.arms_front:
		_part("arm", al)
		_part("arm", ar, true)
	if p.prop_hand == "both":
		_draw_prop(p, bt)
	if not wig_attached:
		_part("wig", ct * Transform2D(wig_rot, wig_c) * Transform2D(0.0, Vector2(0, 70)))
	if p.dizzy:
		draw_set_transform_matrix(ht)
		for i in 3:
			var a := st * 4.0 + TAU * i / 3.0
			_star(Vector2(cos(a) * 34.0, -92.0 + sin(a) * 9.0), 4.5, COL_SPARK)


func _draw_prop(p: Pose, bt: Transform2D) -> void:
	if p.prop == "" or p.prop_scale <= 0.02:
		return
	var hand := Vector2(0, 20)
	var at := Vector2(23, -38) + hand.rotated(deg_to_rad(p.arm_r))
	if p.prop_hand == "both":
		at = (at + Vector2(-23, -38) + hand.rotated(deg_to_rad(p.arm_l))) * 0.5
	var pxf := bt * Transform2D(p.prop_rot, at + p.prop_off) * Transform2D(0.0, Vector2(p.prop_scale, p.prop_scale), 0.0, Vector2.ZERO)
	_part(p.prop, pxf)
	if p.prop == "pocketwatch" and widgets:
		draw_set_transform_matrix(pxf)
		var sec := widgets.sw_elapsed
		if state == "hometime":
			sec = float(Time.get_datetime_dict_from_system()["second"])
		var a := sec / 60.0 * TAU
		_line(Vector2.ZERO, Vector2(0, -5.8).rotated(a), COL_ANGER, 0.8)
		_ell(Vector2.ZERO, 0.9, 0.9, COL_ANGER)


func _draw_bald() -> void:
	_ell(Vector2(-15, -70), 8.0, 3.5, Color(1, 1, 1, 0.75), -0.5)
	_ell(Vector2(-5, -76), 2.0, 1.5, Color(1, 1, 1, 0.7))
	# a single brave little curl
	var w := sin(t_total * 7.0) * 0.25
	var base := Vector2(1, -82)
	var pts := PackedVector2Array()
	for k in 6:
		pts.append(Vector2(sin(k * 0.5) * 1.2, -k * 1.5))
	var cc := Vector2(3.2, -9.0)
	for k in 11:
		var a := PI + k * 0.17 * PI
		pts.append(cc + Vector2(cos(a), sin(a)) * 3.2 * (1.0 - k * 0.04))
	for k in pts.size():
		pts[k] = base + pts[k].rotated(w)
	draw_polyline(pts, COL_HAIR_DARK, 2.0, true)


func _draw_face(p: Pose) -> void:
	var spec: Array = FACES.get(p.face, FACES["normal"])
	var eyes: String = spec[0]
	var mouth: String = spec[1]
	var brows: String = spec[2]
	if blinking > 0.0 and eyes in ["open", "teary", "big"]:
		eyes = "closed"
	var o := Vector2(p.look.x * 4.0, p.look.y * 2.5)

	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		if p.blush > 0.01:
			var c := Vector2(24.0 * sx, -24.0) + o * 0.5
			_ell(c, 5.5, 3.2, Color(COL_BLUSH, 0.5 * p.blush))
			if p.blush > 0.75:
				for j in 3:
					var x := c.x - 2.5 + j * 2.5
					_line(Vector2(x + 1.0, c.y - 1.5), Vector2(x - 1.0, c.y + 1.5), Color(COL_BLUSH.darkened(0.2), 0.8), 0.8)

		var e := Vector2(15.0 * sx, -33.0) + o
		match eyes:
			"open", "teary":
				_ell(e, 5.0, 6.0, COL_EYE)
				var hr := 2.3 if eyes == "teary" else 1.8
				_ell(e + Vector2(-1.7, -2.3), hr, hr, Color.WHITE)
				_ell(e + Vector2(1.8, 2.2), 0.85, 0.85, Color(1, 1, 1, 0.9))
				if eyes == "teary":
					_arc(e + Vector2(0, 1.0), 5.6, 0.25 * PI, 0.75 * PI, Color(COL_SWEAT, 0.9), 1.2)
			"big":
				_ell(e, 5.8, 7.0, COL_EYE)
				_ell(e + Vector2(-2.0, -2.6), 2.3, 2.3, Color.WHITE)
				_ell(e + Vector2(2.0, 2.6), 1.1, 1.1, Color(1, 1, 1, 0.9))
			"closed":
				_arc(e, 4.5, 0.15 * PI, 0.85 * PI, COL_EYE, 1.8)
			"happy":
				_arc(e + Vector2(0, 2.0), 4.6, 1.15 * PI, 1.85 * PI, COL_EYE, 2.0)
			"squint":
				_polyline(PackedVector2Array([e + Vector2(4.0 * sx, -3.2), e + Vector2(-3.0 * sx, 0), e + Vector2(4.0 * sx, 3.2)]), COL_EYE, 1.9)
			"dizzy":
				var sp := PackedVector2Array()
				for k in 18:
					var a := k * 0.7 + st * 6.0 * sx
					sp.append(e + Vector2(cos(a), sin(a)) * (0.6 + k * 0.27))
				_polyline(sp, COL_EYE, 1.3)

		match brows:
			"soft", "raised":
				var by := -40.5 if brows == "soft" else -43.0
				_arc(Vector2(15.0 * sx, by) + o, 5.5, 1.25 * PI, 1.75 * PI, COL_LINE, 1.7)
			"angry":
				_line(Vector2(20.0 * sx, -45.0) + o, Vector2(10.0 * sx, -41.5) + o, COL_LINE, 1.8)
			"worried":
				_line(Vector2(20.0 * sx, -41.5) + o, Vector2(10.0 * sx, -45.5) + o, COL_LINE, 1.8)

	_ell(Vector2(0, -26.5) + o, 1.5 + p.nose_red * 1.2, 1.3 + p.nose_red * 1.0, COL_NOSE.lerp(Color("#ff5a6a"), p.nose_red))

	var m := Vector2(0, -24) + o
	match mouth:
		"smile":
			_arc(m + Vector2(0, -3.5), 5.0, 0.2 * PI, 0.8 * PI, COL_LINE, 1.6)
		"open_smile":
			var pts := PackedVector2Array()
			for k in 13:
				var a := PI * k / 12.0
				pts.append(m + Vector2(0, -1) + Vector2(cos(a) * 5.0, sin(a) * 5.0))
			draw_colored_polygon(pts, COL_MOUTH)
			_ell(m + Vector2(0, 2.4), 2.6, 1.4, COL_TONGUE)
			pts.append(pts[0])
			_polyline(pts, COL_LINE, 1.2)
		"o":
			_ell(m + Vector2(0, 2), 2.2, 2.6, COL_MOUTH)
		"o_small":
			_ell(m + Vector2(0, 1.5), 1.6, 1.8, COL_MOUTH)
		"talk":
			var ry := 1.5 + 3.5 * p.mouth_open
			_ell(m + Vector2(0, 2), 4.0, ry, COL_MOUTH)
			_ell(m + Vector2(0, 2 + ry * 0.5), 2.2, maxf(0.6, ry * 0.35), COL_TONGUE)
		"wavy":
			var wp := PackedVector2Array()
			for k in 9:
				var x := -5.0 + k * 1.25
				wp.append(m + Vector2(x, 1.0 + sin(x * 1.3) * 0.9))
			_polyline(wp, COL_LINE, 1.5)
		"flat":
			_line(m + Vector2(-4, 1), m + Vector2(4, 1), COL_LINE, 1.6)
		"frown":
			_arc(m + Vector2(0, 4.5), 4.5, 1.2 * PI, 1.8 * PI, COL_LINE, 1.6)
		"pout":
			_polyline(PackedVector2Array([m + Vector2(-3, 2.5), m + Vector2(0, 0), m + Vector2(3, 2.5)]), COL_LINE, 1.6)

	if p.nose_bubble > 0.02:
		var r := 1.5 + 5.5 * p.nose_bubble
		var c := Vector2(2.0 + r * 0.8, -25.5 + r * 0.3) + o
		_ell(c, r, r, Color(0.75, 0.9, 1.0, 0.45))
		_arc(c, r, 0.0, TAU, Color(0.45, 0.65, 0.9, 0.8), 0.8)
		_ell(c + Vector2(-r * 0.35, -r * 0.35), r * 0.22, r * 0.22, Color(1, 1, 1, 0.9))


func _draw_particles() -> void:
	draw_set_transform_matrix(view_xf)
	for p: Particle in particles:
		var a := clampf(p.life / 0.3, 0.0, 1.0)
		var age := p.max_life - p.life
		match p.kind:
			"heart":
				var pop := minf(age / 0.15, 1.0)
				_heart(p.pos + Vector2(sin(age * 6.0) * 3.0, 0), 7.0 * p.size * pop, Color(COL_HEART, a))
			"spark":
				var k := sin(clampf(age / p.max_life, 0.0, 1.0) * PI)
				_sparkle(p.pos, 6.0 * p.size * k, COL_SPARK, p.rot)
			"dust":
				var g := age / p.max_life
				_ell(p.pos, p.size * (1.0 + g), p.size * (1.0 + g) * 0.8, Color(COL_DUST, 0.8 * (1.0 - g)))
			"note":
				_note(p.pos + Vector2(sin(age * 5.0) * 3.0, 0), Color(p.color, a))
			"sweat":
				_drop(p.pos, 3.0, Color(COL_SWEAT, a))
			"coin":
				var w := absf(cos(p.rot)) * 4.2 + 0.6
				_ell(p.pos, w + 0.8, 5.0, Color("#b07c18", a))
				_ell(p.pos, w, 4.2, Color("#f2c14e", a))
				_ell(p.pos + Vector2(-w * 0.3, -1.4), w * 0.35, 1.2, Color(1.0, 0.96, 0.8, a))
			"confetti":
				var cp := PackedVector2Array([Vector2(-2, -1.2), Vector2(2, -1.2), Vector2(2, 1.2), Vector2(-2, 1.2)])
				for k in 4:
					cp[k] = p.pos + (cp[k] * p.size).rotated(p.rot)
				draw_colored_polygon(cp, Color(p.color, a))
			"ink":
				var g := clampf((age - 0.05) / 0.1, 0.0, 1.0)
				_ell(p.pos, p.size * g, p.size * g * 0.85, Color(p.color, a * 0.9))
			"steam":
				var g := age / p.max_life
				var sp := PackedVector2Array()
				for k in 5:
					sp.append(p.pos + Vector2(sin(k * 1.4 + age * 6.0) * 1.8, -k * 2.5))
				_polyline(sp, Color(1, 1, 1, 0.75 * (1.0 - g) * minf(age / 0.2, 1.0)), 1.6)
			"anger":
				_anger(p.pos, 1.0 + 0.15 * sin(age * 14.0), Color(COL_ANGER, a))
	for p: Particle in particles:
		var a := clampf(p.life / 0.3, 0.0, 1.0)
		var age := p.max_life - p.life
		if p.kind == "text":
			var pop := _ease_out_back(age / 0.2)
			_text_px(p.pos, p.text, p.size * maxf(pop, 0.1), Color(p.color, a), Color(1, 1, 1, a))
		elif p.kind == "z":
			_text_px(p.pos + Vector2(sin(age * 3.0) * 4.0, 0), p.text, p.size + age * 4.0, Color(p.color, a), Color(1, 1, 1, a))


func _draw_bubble() -> void:
	bubble_rect = Rect2()
	if bubble_left <= 0.0 or bubble_text.is_empty():
		return
	var s := pet_scale
	var k := _ease_out_back(bubble_t / 0.18) * clampf(bubble_left / 0.15, 0.0, 1.0)
	if k <= 0.05:
		return
	var fs := maxi(8, roundi(15.0 * s))
	var lines := bubble_text.split("\n")
	var line_h := font.get_height(fs)
	var text_w := 0.0
	for line in lines:
		text_w = maxf(text_w, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var tip := view_xf * (char_off + pose.root + Vector2(0, -146))
	var size := Vector2(text_w + 20.0 * s, line_h * lines.size() + 12.0 * s) * k
	var win := Vector2(get_window().size)
	var cx := clampf(tip.x, size.x * 0.5 + 2.0, maxf(size.x * 0.5 + 2.0, win.x - size.x * 0.5 - 2.0))
	var rect := Rect2(Vector2(cx - size.x * 0.5, tip.y - 9.0 * s * k - size.y), size)
	var bx := clampf(tip.x, rect.position.x + 10.0 * s, rect.end.x - 10.0 * s)
	var tw := 6.0 * s * k
	var bw := 2.0 * s

	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_colored_polygon(PackedVector2Array([
		Vector2(bx - tw - bw, rect.end.y - 2.0), Vector2(bx + tw + bw, rect.end.y - 2.0), tip + Vector2(0, bw * 1.2)]), COL_OUTLINE)
	bubble_style.draw(get_canvas_item(), rect)
	draw_colored_polygon(PackedVector2Array([
		Vector2(bx - tw, rect.end.y - bw - 1.0), Vector2(bx + tw, rect.end.y - bw - 1.0), tip]), Color.WHITE)
	if k > 0.7:
		var top_y := rect.get_center().y - line_h * lines.size() * 0.5
		for i in lines.size():
			var lw := font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var tp := Vector2(rect.get_center().x - lw * 0.5, top_y + line_h * i + font.get_ascent(fs))
			draw_string(font, tp, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, COL_OUTLINE)
	bubble_rect = rect.grow(bw * 2.0).expand(tip + Vector2(0, bw * 2.0))


func _text_px(at: Vector2, text: String, size_u: float, col: Color, outline_col: Color) -> void:
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var fs := maxi(6, roundi(size_u * pet_scale))
	var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var p := view_xf * at + Vector2(-ts.x * 0.5, font.get_ascent(fs) * 0.4)
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, roundi(4.0 * pet_scale)), outline_col)
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	draw_set_transform_matrix(view_xf)


# ----------------------------------------------------------------------
# Shape helpers (all in the current draw transform)
# ----------------------------------------------------------------------

func _ell(c: Vector2, rx: float, ry: float, col: Color, rot := 0.0) -> void:
	if rx < 0.05 or ry < 0.05 or col.a <= 0.0:
		return
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, col, 0.6, true)


func _arc(c: Vector2, r: float, a0: float, a1: float, col: Color, w: float) -> void:
	draw_arc(c, r, a0, a1, 16, col, w, true)


func _line(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	draw_line(a, b, col, w, true)


func _polyline(pts: PackedVector2Array, col: Color, w: float) -> void:
	draw_polyline(pts, col, w, true)


func _heart(c: Vector2, size: float, col: Color) -> void:
	if size < 0.3:
		return
	var pts := PackedVector2Array()
	for i in 24:
		var t := TAU * i / 24.0
		var x := 16.0 * pow(sin(t), 3.0)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(c + Vector2(x, y) * size / 16.0)
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, Color(col.darkened(0.25), col.a), 1.0, true)


func _sparkle(c: Vector2, r: float, col: Color, rot: float) -> void:
	if r < 0.3:
		return
	var pts := PackedVector2Array()
	for i in 8:
		var a := rot + PI * i / 4.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.3))
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, col, 0.6, true)


func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + PI * i / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, col.darkened(0.3), 0.8, true)


func _drop(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -r * 1.8)])
	for i in 13:
		var a := -0.15 * PI + 1.3 * PI * i / 12.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, Color(col.darkened(0.25), col.a), 0.8, true)


func _note(c: Vector2, col: Color) -> void:
	_ell(c, 3.0, 2.3, col, -0.4)
	_line(c + Vector2(2.6, -0.5), c + Vector2(2.6, -10.0), col, 1.3)
	_polyline(PackedVector2Array([c + Vector2(2.6, -10.0), c + Vector2(6.0, -7.0), c + Vector2(6.0, -5.0)]), col, 1.3)


func _anger(c: Vector2, k: float, col: Color) -> void:
	for i in 4:
		var sx := -1.0 if i % 2 == 0 else 1.0
		var sy := -1.0 if i < 2 else 1.0
		_polyline(PackedVector2Array([
			c + Vector2(sx * 1.5, sy * 5.0) * k,
			c + Vector2(sx * 1.5, sy * 1.5) * k,
			c + Vector2(sx * 5.0, sy * 1.5) * k]), col, 1.8)


func _smooth(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func _ease_out_back(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	var c := 1.70158
	return 1.0 + (c + 1.0) * pow(x - 1.0, 3.0) + c * pow(x - 1.0, 2.0)
