extends Node
## Original offline paper-craft-village feedback. No music, external audio,
## persistent buses, autoplay, microphone or network permissions.
const RATE := 16000
const VOICE_COUNT := 3
const CUE_SECONDS := {
	"click":0.075, "construct":0.265, "blocked":0.160,
	"complete":0.315, "alert":0.40, "raid_success":0.58, "raid_loss":0.52
}
const PRIORITY := {"click":0,"construct":1,"blocked":2,"complete":2,"alert":3,"raid_success":3,"raid_loss":3}
const COOLDOWN_MS := {"click":55,"construct":85,"blocked":140,"complete":180,"alert":280,"raid_success":350,"raid_loss":350}
const PEAK_LIMIT := 0.16
var muted := false
var volume := 0.74
var paused := false
var _bank: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _priority: Array[int] = []
var _stamp: Array[int] = []
var _last: Dictionary = {}
var _serial := 0

func _ready() -> void:
	build_bank()

func build_bank() -> void:
	if not _bank.is_empty():
		return
	for key: String in CUE_SECONDS:
		_bank[key] = _synthesize(key,float(CUE_SECONDS[key]))
	for i in VOICE_COUNT:
		var v := AudioStreamPlayer.new()
		v.name = "FeedbackVoice%d" % i
		v.volume_db = _gain()
		# Inherits the game's pause mode; explicit pause/resume also supported.
		add_child(v)
		_voices.append(v)
		_priority.append(-1)
		_stamp.append(0)

func get_stream(cue: StringName) -> AudioStreamWAV:
	return _bank.get(String(cue)) as AudioStreamWAV

func voice_count() -> int:
	return _voices.size()

func _gain() -> float:
	return linear_to_db(maxf(0.0001,volume))

func set_volume(value: float) -> void:
	volume = clampf(value,0.0,1.0) if is_finite(value) else 0.0
	for v in _voices:
		v.volume_db = _gain()
	if volume<=0.0:
		stop()

func set_muted(value: bool) -> void:
	muted=value
	if muted:
		stop()

func set_paused(value: bool) -> void:
	paused=value
	for v in _voices:
		v.stream_paused=value

func stop() -> void:
	for i in _voices.size():
		_voices[i].stop()
		_priority[i]=-1
		_stamp[i]=0
	_last.clear()

## Explicit action result only. Priority protects completions and warnings
## from rapid clicking. Playback never gates simulation or input.
func play(cue: StringName) -> bool:
	var key:=String(cue)
	if not CUE_SECONDS.has(key) or muted or paused or volume<=0.0 or DisplayServer.get_name()=="headless":
		return false
	build_bank()
	var now:=Time.get_ticks_msec()
	if now-int(_last.get(key,-1000))<int(COOLDOWN_MS[key]):
		return false
	var pri:=int(PRIORITY[key])
	var busy: Array[bool]=[]
	for v in _voices:
		busy.append(v.playing)
	var chosen:=select_voice(busy,_priority,_stamp,pri)
	if chosen<0:
		return false
	var voice:=_voices[chosen]
	voice.stop()
	voice.stream=_bank[key]
	voice.stream_paused=false
	_serial+=1
	_stamp[chosen]=_serial
	_priority[chosen]=pri
	_last[key]=now
	voice.play()
	return true

## Deterministic allocation policy, shared by playback and native QA.
## Free slot first, then oldest of the lowest-priority busy voices. A
## lower-priority event cannot steal from higher-priority sound feedback.
static func select_voice(busy: Array[bool], priorities: Array[int], stamps: Array[int], requested: int) -> int:
	if busy.size()!=VOICE_COUNT or priorities.size()!=VOICE_COUNT or stamps.size()!=VOICE_COUNT:
		return -1
	for i in busy.size():
		if not busy[i]:
			return i
	var best:=0
	for i in range(1,busy.size()):
		if priorities[i]<priorities[best] or (priorities[i]==priorities[best] and stamps[i]<stamps[best]):
			best=i
	return best if priorities[best]<=requested else -1

## Short damped struck resonances, with no sung or musical phrase.
func _knock(t: float, frequency: float, decay: float) -> float:
	if t<0.0:
		return 0.0
	var attack:=minf(1.0,t*500.0)
	return sin(TAU*frequency*t)*exp(-decay*t)*attack

func _synthesize(key: String,duration: float) -> AudioStreamWAV:
	var count:=ceili(duration*RATE)
	var bytes:=PackedByteArray()
	bytes.resize(count*2)
	var rng:=RandomNumberGenerator.new()
	rng.seed=51713+int(CUE_SECONDS.keys().find(key))*137
	var low:=0.0
	for i in count:
		var t:=float(i)/RATE
		var noise:=rng.randf_range(-1.0,1.0)
		low=lerpf(low,noise,0.25)
		var sample_value:=0.0
		match key:
			"click":
				# Soft paper tab motion and one muted mechanical tick.
				sample_value=0.085*low*exp(-65.0*t)+0.048*_knock(t,530.0,62.0)
			"construct":
				# Warm wood seating, supported by a smaller delayed stone tap.
				sample_value=0.105*_knock(t,164.0,24.0)+0.072*low*exp(-26.0*t)+0.042*_knock(t-0.115,402.0,42.0)
			"blocked":
				# Single low padded refusal, quieter and distinct from alert.
				sample_value=0.078*_knock(t,129.0,35.0)+0.063*low*exp(-35.0*t)
			"complete":
				# Satisfying quiet latch/click with settling paper/wood rustle.
				sample_value=0.082*_knock(t,225.0,24.0)+0.052*_knock(t-0.105,390.0,34.0)+0.05*low*exp(-15.0*t)
			"alert":
				# Two urgent hollow knocks at identical resonant frequency,
				# not a tune or borrowed fanfare.
				sample_value=0.095*_knock(t,245.0,20.0)+0.04*_knock(t,615.0,31.0)+0.079*_knock(t-0.145,245.0,24.0)+0.032*_knock(t-0.145,615.0,34.0)
			"raid_success":
				sample_value=.092*_knock(t,188.0,17.0)+.06*_knock(t-.07,437.0,20.0)+.04*_knock(t-.23,630.0,23.0)+.024*low*exp(-7.0*t)
			"raid_loss":
				sample_value=.103*_knock(t,104.0,13.0)+.068*_knock(t-.18,129.0,15.0)+.026*low*exp(-7.0*t)
		var edge:=minf(1.0,minf(t/0.004,(duration-t)/0.020))
		sample_value=clampf(sample_value*maxf(0.0,edge),-PEAK_LIMIT,PEAK_LIMIT)
		bytes.encode_s16(i*2,roundi(sample_value*32767.0))
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.stereo=false
	stream.mix_rate=RATE
	stream.data=bytes
	stream.loop_mode=AudioStreamWAV.LOOP_DISABLED
	return stream

func _exit_tree() -> void:
	stop()
