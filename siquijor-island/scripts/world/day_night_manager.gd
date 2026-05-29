extends Timer

signal phase_changed(phase: String)

enum Phase { DAY, NIGHT }

const DAY_DURATION := 180.0
const NIGHT_DURATION := 120.0

var current_phase: Phase = Phase.DAY
var time_remaining: float = DAY_DURATION

func _ready() -> void:
	timeout.connect(_on_timer_timeout)
	_start_phase(Phase.DAY)

func _process(delta: float) -> void:
	time_remaining = maxf(time_remaining - delta, 0.0)

func _on_timer_timeout() -> void:
	if current_phase == Phase.DAY:
		_start_phase(Phase.NIGHT)
	else:
		_start_phase(Phase.DAY)

func _start_phase(phase: Phase) -> void:
	current_phase = phase
	match phase:
		Phase.DAY:
			time_remaining = DAY_DURATION
			start(DAY_DURATION)
			phase_changed.emit("day")
		Phase.NIGHT:
			time_remaining = NIGHT_DURATION
			start(NIGHT_DURATION)
			phase_changed.emit("night")

func is_day() -> bool:
	return current_phase == Phase.DAY

func skip_to_morning() -> void:
	_start_phase(Phase.DAY)

func skip_to_sunset() -> void:
	_start_phase(Phase.NIGHT)
