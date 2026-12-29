extends Node
## Sovereign offline environment bed; original non-musical wind, stream,
## sparse synthetic birds. No audio playback in headless regression mode.
const PATH="res://audio/forest_ambience.wav"
var enabled:=true
var paused:=false
var player:AudioStreamPlayer
func _ready()->void:
	player=AudioStreamPlayer.new()
	player.name="ForestAmbienceVoice"
	player.volume_db=-7.5
	add_child(player)
	var stream=load(PATH) as AudioStreamWAV
	if stream!=null:
		stream=stream.duplicate(true) as AudioStreamWAV
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin=0
		stream.loop_end=roundi(stream.get_length()*stream.mix_rate)
		player.stream=stream
	_apply()
func set_enabled(value:bool)->void:
	enabled=value
	_apply()
func set_paused(value:bool)->void:
	paused=value
	_apply()
func _apply()->void:
	if not is_instance_valid(player):return
	if not enabled or DisplayServer.get_name()=="headless":
		player.stop()
		return
	if paused:
		player.stream_paused=true
		return
	player.stream_paused=false
	if player.stream!=null and not player.playing:player.play()
func _exit_tree()->void:
	if is_instance_valid(player):player.stop()
