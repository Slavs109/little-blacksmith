extends SceneTree
const Feedback:=preload("res://audio/village_feedback.gd")
var checks:=0
var failures:=0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)
func run() -> void:
	var audio:=Feedback.new()
	root.add_child(audio)
	await process_frame
	check(audio.voice_count()==Feedback.VOICE_COUNT and audio.voice_count()==3,"three bounded voices")
	var signatures: Dictionary={}
	var max_peak:=0.0
	for key: String in Feedback.CUE_SECONDS:
		var w:=audio.get_stream(StringName(key))
		check(w!=null,key+" native waveform")
		if w==null:
			continue
		var count:=ceili(float(Feedback.CUE_SECONDS[key])*Feedback.RATE)
		check(w.format==AudioStreamWAV.FORMAT_16_BITS and w.mix_rate==Feedback.RATE and not w.stereo,key+" mono PCM")
		check(w.loop_mode==AudioStreamWAV.LOOP_DISABLED and w.data.size()==count*2,key+" exact nonloop sample count")
		var peak:=0.0
		var energy:=0.0
		for i in count:
			var value:=float(w.data.decode_s16(i*2))/32767.0
			peak=maxf(peak,absf(value))
			energy+=value*value
		var rms:=sqrt(energy/maxf(1.0,float(count)))
		max_peak=maxf(max_peak,peak)
		check(peak>0.004 and peak<=Feedback.PEAK_LIMIT+0.0001 and rms>0.001,key+" audible safe measured levels")
		check(absf(float(w.data.decode_s16(0))/32767.0)<0.002 and absf(float(w.data.decode_s16((count-1)*2))/32767.0)<0.003,key+" smooth ends")
		var digest:=w.data.hex_encode().sha256_text()
		check(not signatures.has(digest),key+" distinct PCM samples")
		signatures[digest]=true
		var rebuilt:AudioStreamWAV=audio._synthesize(key,float(Feedback.CUE_SECONDS[key]))
		check(rebuilt.data==w.data,key+" deterministic original synthesis")
		print("SFX ",key," samples=",count," peak=",peak," rms=",rms," digest=",digest)
	check(max_peak*Feedback.VOICE_COUNT<0.50,"theoretical worst three-voice peak below 0.50 full-scale")
	check(Feedback.select_voice([true,false,true],[3,-1,2],[1,0,2],0)==1,"free voice preferred")
	check(Feedback.select_voice([true,true,true],[2,3,2],[6,3,4],3)==2,"priority and oldest-tie replacement")
	check(Feedback.select_voice([true,true,true],[3,2,1],[1,2,3],0)==-1,"click cannot interrupt higher-priority cues")
	check(Feedback.select_voice([true,true,true],[0,3,1],[3,1,2],3)==0,"raid alert can replace low-priority click")
	check(Feedback.select_voice([true,true],[0,0],[0,1],1)==-1,"invalid voice list rejected")
	check(audio.get_stream(&"invalid")==null and not audio.play(&"invalid"),"reject unknown cue")
	audio.set_volume(-1.0)
	check(audio.volume==0.0 and not audio.play(&"click"),"zero volume silent")
	audio.set_volume(6.0)
	check(audio.volume==1.0,"upper clamp")
	audio.set_volume(NAN)
	check(audio.volume==0.0,"nonfinite gain rejected")
	audio.set_volume(0.65)
	check(is_equal_approx(audio.volume,0.65),"stored user gain")
	audio.set_muted(true)
	check(audio.muted and not audio.play(&"construct"),"mute blocks feedback")
	audio.set_muted(false)
	check(not audio.muted and is_equal_approx(audio.volume,0.65),"mute independent of gain")
	audio.set_paused(true)
	check(audio.paused and not audio.play(&"alert"),"pause suppresses cues")
	audio.set_paused(false)
	check(not audio.paused,"resume state")
	if DisplayServer.get_name()=="headless":
		check(not audio.play(&"click") and not audio.play(&"complete") and not audio.play(&"alert"),"headless suppression")
	var voices:=root.find_children("*","AudioStreamPlayer",true,false)
	check(voices.size()==Feedback.VOICE_COUNT,"no hidden players or music")
	check(voices.filter(func(v):return v.playing).is_empty(),"no test autoplay")
	audio.stop()
	check(voices.filter(func(v):return v.playing).is_empty(),"stop releases all voices")
	audio.queue_free()
	await process_frame
	check(root.find_children("*","AudioStreamPlayer",true,false).is_empty(),"scene teardown")
	print("FABLESTEAD_SFX_TEST checks=",checks," failures=",failures)
	quit(1 if failures else 0)
