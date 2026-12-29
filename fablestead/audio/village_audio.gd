extends Node
## Fablestead offline original paper-craft audio. No external recordings,
## licensed music, network access, or global AudioServer bus changes.
const RATE := 16000
const VOICE_COUNT := 4
const CUE_SECONDS := {"tap":0.085,"build_wood":0.25,"build_stone":0.28,"upgrade":0.34,"trade":0.21,"reward":0.44,"event":0.32,"blocked":0.16}
const PRIORITY := {"tap":0,"trade":1,"build_wood":1,"build_stone":1,"upgrade":2,"blocked":2,"event":3,"reward":3}
var auto_start := true
var running := false
var paused := false
var daylight := 0.75
var _enabled := {"music":true,"ambience":true,"sfx":true}
var _levels := {"music":0.50,"ambience":0.70,"sfx":0.85}
var _bank: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _priorities: Array[int] = []
var _stamps: Array[int] = []
var _last_play: Dictionary = {}
var _serial := 0
var _music: AudioStreamPlayer
var _ambience: AudioStreamPlayer

func _ready() -> void:
	build_bank()
	if auto_start and DisplayServer.get_name() != "headless":
		call_deferred("start")

func build_bank() -> void:
	if not _bank.is_empty(): return
	for key: String in CUE_SECONDS:
		_bank[key] = _cue(key, float(CUE_SECONDS[key]))
	_bank["music"] = _bed(true)
	_bank["ambience"] = _bed(false)
	_music = AudioStreamPlayer.new()
	_music.name = "OriginalMusic"; _music.stream = _bank.music; add_child(_music)
	_ambience = AudioStreamPlayer.new()
	_ambience.name = "NatureAmbience"; _ambience.stream = _bank.ambience; add_child(_ambience)
	for i in VOICE_COUNT:
		var voice := AudioStreamPlayer.new()
		voice.name = "CueVoice%d" % i; add_child(voice)
		_voices.append(voice); _priorities.append(-1); _stamps.append(0)
	_apply_levels()

func get_stream(cue: StringName) -> AudioStreamWAV:
	return _bank.get(String(cue)) as AudioStreamWAV
func voice_count() -> int:
	return _voices.size()
func category_enabled(category: StringName) -> bool:
	return bool(_enabled.get(String(category),false))
func category_level(category: StringName) -> float:
	return float(_levels.get(String(category),0.0))
func _gain(v: float) -> float:
	return linear_to_db(maxf(0.0001,v))
func _safe_level(v: float) -> float:
	return clampf(v,0.0,1.0) if is_finite(v) else 0.0
func _apply_levels() -> void:
	if is_instance_valid(_music): _music.volume_db = _gain(float(_levels.music))
	if is_instance_valid(_ambience): _ambience.volume_db = _gain(float(_levels.ambience)*(0.55+0.45*daylight))
	for v in _voices: v.volume_db = _gain(float(_levels.sfx))
func set_levels(music: float, ambience: float, sfx: float) -> void:
	_levels.music = _safe_level(music); _levels.ambience = _safe_level(ambience); _levels.sfx = _safe_level(sfx)
	_apply_levels()
func set_environment(value: float) -> void:
	daylight = _safe_level(value); _apply_levels()
func set_enabled(category: StringName, enabled: bool) -> void:
	var key := String(category)
	if not _enabled.has(key): return
	_enabled[key] = enabled
	if key == "sfx" and not enabled:
		for v in _voices: v.stop()
	_sync_loops()
func start() -> bool:
	if DisplayServer.get_name() == "headless": return false
	build_bank(); running = true; _sync_loops(); return true
func stop() -> void:
	running = false
	if is_instance_valid(_music): _music.stop()
	if is_instance_valid(_ambience): _ambience.stop()
	for v in _voices: v.stop()
	_last_play.clear()
func set_paused(value: bool) -> void:
	paused = value
	for v in _voices: v.stream_paused = value
	_sync_loops()
func _sync_loops() -> void:
	if not is_instance_valid(_music): return
	_sync_loop(_music,"music")
	_sync_loop(_ambience,"ambience")
func _sync_loop(p: AudioStreamPlayer, key: String) -> void:
	if not running or not bool(_enabled[key]): p.stop(); return
	if not p.playing and not paused: p.play()
	p.stream_paused = paused
func play(cue: StringName) -> bool:
	var key := String(cue)
	if not CUE_SECONDS.has(key) or not running or paused or not bool(_enabled.sfx) or float(_levels.sfx)<=0.0 or DisplayServer.get_name()=="headless": return false
	var now := Time.get_ticks_msec()
	if now-int(_last_play.get(key,-1000))<65: return false
	var pri := int(PRIORITY[key]); var chosen := -1
	for i in _voices.size():
		if not _voices[i].playing: chosen=i; break
	if chosen<0:
		for i in _voices.size():
			if chosen<0 or _priorities[i]<_priorities[chosen] or (_priorities[i]==_priorities[chosen] and _stamps[i]<_stamps[chosen]): chosen=i
		if _priorities[chosen]>pri: return false
	var voice := _voices[chosen]
	voice.stop(); voice.stream = _bank[key]; voice.stream_paused=false
	_serial+=1; _stamps[chosen]=_serial; _priorities[chosen]=pri; _last_play[key]=now
	voice.play(); return true

func _wav(samples: PackedByteArray, count: int, looping: bool) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format=AudioStreamWAV.FORMAT_16_BITS; w.mix_rate=RATE; w.stereo=false; w.data=samples
	if looping:
		w.loop_mode=AudioStreamWAV.LOOP_FORWARD; w.loop_begin=0; w.loop_end=count
	return w
func _pluck(t: float, f: float, decay: float) -> float:
	if t<0.0: return 0.0
	return sin(TAU*f*t)*exp(-decay*t)*minf(t*300.0,1.0)
func _cue(key: String, duration: float) -> AudioStreamWAV:
	var count := ceili(duration*RATE); var data := PackedByteArray(); data.resize(count*2)
	var rng := RandomNumberGenerator.new(); rng.seed=3327+int(CUE_SECONDS.keys().find(key))*721
	var low := 0.0
	for i in count:
		var t := float(i)/RATE
		var noise := rng.randf_range(-1.0,1.0); low=lerpf(low,noise,0.22)
		var sample_value := 0.0
		match key:
			"tap": sample_value=0.06*_pluck(t,540.0,55.0)+0.08*low*exp(-65.0*t)
			"build_wood": sample_value=0.09*_pluck(t,170.0,19.0)+0.07*low*exp(-22.0*t)+0.045*_pluck(t-0.105,235.0,22.0)
			"build_stone": sample_value=0.07*_pluck(t,360.0,26.0)+0.035*_pluck(t,970.0,38.0)+0.055*(noise-low)*exp(-31.0*t)+0.04*_pluck(t-0.13,490.0,29.0)
			"upgrade": sample_value=0.06*_pluck(t,185.0,18.0)+0.045*_pluck(t-0.09,290.0,16.0)+0.045*low*exp(-17.0*t)
			"trade": sample_value=0.09*low*exp(-14.0*t)+0.035*_pluck(t-0.06,490.0,30.0)
			"reward": sample_value=0.055*_pluck(t,392.0,8.0)+0.04*_pluck(t-0.08,659.0,10.0)+0.023*_pluck(t-0.08,1317.0,14.0)
			"event": sample_value=0.07*_pluck(t,220.0,13.0)+0.045*_pluck(t-0.105,277.0,15.0)+0.035*low*exp(-13.0*t)
			"blocked": sample_value=0.075*_pluck(t,137.0,29.0)+0.045*low*exp(-24.0*t)
		var edge := minf(1.0,minf(t/0.004,(duration-t)/0.018))
		data.encode_s16(i*2,roundi(clampf(sample_value*maxf(0.0,edge),-0.14,0.14)*32767.0))
	return _wav(data,count,false)

## Original slow, non-hook ambient pad (Sound tool unavailable in this execution).
## The 12s breathing chord bed and nature loop use deterministic synthesis.
func _bed(is_music: bool) -> AudioStreamWAV:
	var duration := 12.0 if is_music else 8.0
	var count := int(duration*RATE); var data := PackedByteArray(); data.resize(count*2)
	var rng := RandomNumberGenerator.new(); rng.seed=5831
	var low := 0.0; var drift := 0.0
	for i in count:
		var t := float(i)/RATE
		var edge := smoothstep(0.0,0.35,t)*smoothstep(0.0,0.35,duration-t)
		var sample_value := 0.0
		if is_music:
			# Sustained open voicings with slow overlap, no borrowed melody.
			var swell := 0.62+0.38*cos(TAU*t/6.0)
			var shift := smoothstep(2.8,4.8,t)*(1.0-smoothstep(8.0,10.0,t))
			var a := sin(TAU*130.8128*t)+0.50*sin(TAU*196.0*t)+0.35*sin(TAU*293.6648*t)
			var b := sin(TAU*110.0*t)+0.50*sin(TAU*164.8138*t)+0.35*sin(TAU*246.9417*t)
			sample_value=0.035*lerpf(a,b,shift)*swell+0.008*sin(TAU*523.2511*t)*pow(sin(PI*t/12.0),2.0)
		else:
			var n := rng.randf_range(-1.0,1.0); low=lerpf(low,n,0.045); drift=lerpf(drift,n,0.0009)
			sample_value=0.067*low+0.16*drift+0.009*sin(TAU*0.75*t)
			# Short airy bird-like natural calls, not a tune.
			for onset: float in [1.8,5.5,6.12]:
				var u:=t-onset
				if u>=0.0 and u<0.18: sample_value+=0.013*sin(TAU*(1600.0*u-1100.0*u*u))*sin(PI*u/0.18)
		data.encode_s16(i*2,roundi(clampf(sample_value*edge,-0.07,0.07)*32767.0))
	return _wav(data,count,true)
func _exit_tree() -> void:
	stop()
