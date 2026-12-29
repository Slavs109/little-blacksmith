extends SceneTree
const Ambient=preload("res://audio/ambience.gd")
var checks:=0
var failures:=0
func _initialize():run.call_deferred()
func ck(v:bool,label:String):
	checks+=1
	if not v:failures+=1;printerr("FAIL ",label)
func run():
	var ambient=Ambient.new();root.add_child(ambient);await process_frame
	var stream:AudioStreamWAV=ambient.player.stream
	ck(stream!=null,"actual original native PCM")
	if stream!=null:
		ck(stream.stereo and stream.mix_rate==24000 and absf(stream.get_length()-24.0)<.01,"24s stereo native environment loop")
		ck(stream.loop_mode==AudioStreamWAV.LOOP_FORWARD and stream.loop_begin==0 and stream.loop_end==24*24000,"forward loop boundaries")
		var pcm:PackedByteArray=stream.data
		var size:=pcm.size()
		ck(size==24*24000*4,"exact PCM data length")
		var peak:=0.0;var sum:=0.0
		for i in range(0,size,64):
			var v:=float(pcm.decode_s16(i))/32767.0
			peak=maxf(peak,absf(v));sum+=v*v
		ck(peak>.02 and peak<.14 and sqrt(sum/(size/64.0))>.005,"measured safe ambient levels")
		var edge:=maxf(absf(float(pcm.decode_s16(0)-pcm.decode_s16(size-4)))/32767.0,absf(float(pcm.decode_s16(2)-pcm.decode_s16(size-2)))/32767.0)
		ck(edge<.006,"seamless near-continuous stereo edge")
	ambient.set_enabled(false)
	ck(not ambient.enabled and not ambient.player.playing,"independent mute")
	ambient.set_enabled(true);ambient.set_paused(true)
	ck(ambient.paused,"lifecycle pause")
	ambient.set_paused(false);ambient.set_enabled(false)
	ambient.queue_free();await process_frame
	var game=load("res://main.tscn").instantiate();root.add_child(game);await process_frame;game.set_process(false)
	game._toggle_motion()
	ck(game.world.reduced_motion,"real settings reduced motion")
	game._toggle_ambient()
	ck(not game.ambient.enabled,"real settings ambience disabled")
	game.feedback.stop();game.ambient.set_enabled(false);game.queue_free();await process_frame
	game=load("res://main.tscn").instantiate();root.add_child(game);await process_frame;game.set_process(false)
	ck(game.world.reduced_motion and not game.ambient.enabled,"preferences persist across relaunch")
	game.feedback.stop();game.ambient.set_enabled(false);game.queue_free();await process_frame
	print("AMBIENCE_TEST ",checks," checks / ",failures," failures")
	quit(1 if failures else 0)
