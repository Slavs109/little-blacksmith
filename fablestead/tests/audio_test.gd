extends SceneTree
const VillageAudio := preload("res://audio/village_audio.gd")
var checks := 0
var failures := 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1; printerr("FAIL ",label)
func run() -> void:
	var audio := VillageAudio.new()
	audio.auto_start = false
	root.add_child(audio)
	await process_frame
	check(audio.voice_count()==VillageAudio.VOICE_COUNT,"bounded four voices")
	var names := VillageAudio.CUE_SECONDS.keys()
	names.append("music"); names.append("ambience")
	for key: String in names:
		var w := audio.get_stream(StringName(key))
		check(w!=null,key+" stream")
		if w==null: continue
		check(w.format==AudioStreamWAV.FORMAT_16_BITS and not w.stereo and w.mix_rate==VillageAudio.RATE,key+" offline PCM format")
		var seconds := 12.0 if key=="music" else (8.0 if key=="ambience" else float(VillageAudio.CUE_SECONDS[key]))
		var count := ceili(seconds*VillageAudio.RATE)
		check(w.data.size()==count*2,key+" exact sample length")
		var peak := 0.0; var energy := 0.0
		for i in count:
			var sample := float(w.data.decode_s16(i*2))/32767.0
			peak=maxf(peak,absf(sample)); energy+=sample*sample
		var rms := sqrt(energy/maxf(1.0,float(count)))
		var looping := key in ["music","ambience"]
		check(peak>0.002 and peak<=(0.0701 if looping else 0.1401) and rms>0.0001,key+" audible bounded signal")
		check(absf(float(w.data.decode_s16(0))/32767.0)<0.002 and absf(float(w.data.decode_s16((count-1)*2))/32767.0)<0.003,key+" smoothed boundary")
		if looping:
			check(w.loop_mode==AudioStreamWAV.LOOP_FORWARD and w.loop_begin==0 and w.loop_end==count,key+" full duration loop")
		else:
			check(w.loop_mode==AudioStreamWAV.LOOP_DISABLED,key+" one shot")
		print("AUDIO ",key," count=",count," seconds=",seconds," peak=",peak," rms=",rms)
	check(audio.get_stream(&"unknown")==null and not audio.play(&"unknown"),"invalid cue rejected")
	check(audio.category_enabled(&"music") and audio.category_enabled(&"ambience") and audio.category_enabled(&"sfx"),"independent toggles initially on")
	audio.set_enabled(&"music",false)
	check(not audio.category_enabled(&"music") and audio.category_enabled(&"ambience") and audio.category_enabled(&"sfx"),"music independent")
	audio.set_enabled(&"ambience",false); audio.set_enabled(&"music",true)
	check(audio.category_enabled(&"music") and not audio.category_enabled(&"ambience") and audio.category_enabled(&"sfx"),"ambience independent")
	audio.set_enabled(&"sfx",false)
	check(not audio.category_enabled(&"sfx") and audio.category_enabled(&"music"),"SFX independent")
	audio.set_enabled(&"bad",true); check(not audio.category_enabled(&"bad"),"unknown category ignored")
	audio.set_levels(-1.0,4.0,NAN)
	check(audio.category_level(&"music")==0.0 and audio.category_level(&"ambience")==1.0 and audio.category_level(&"sfx")==0.0,"gain clamp and finite guard")
	audio.set_levels(0.4,0.6,0.8)
	check(is_equal_approx(audio.category_level(&"music"),0.4) and is_equal_approx(audio.category_level(&"ambience"),0.6) and is_equal_approx(audio.category_level(&"sfx"),0.8),"separate stored gain")
	audio.set_environment(5.0); check(audio.daylight==1.0,"daylight clamp")
	audio.set_paused(true); check(audio.paused and not audio.play(&"reward"),"paused cue blocked")
	audio.set_paused(false); check(not audio.paused,"resume state")
	audio.set_enabled(&"sfx",true)
	if DisplayServer.get_name()=="headless":
		check(not audio.start() and not audio.running and not audio.play(&"reward"),"headless suppresses all autoplay and cues")
		var playing := root.find_children("*","AudioStreamPlayer",true,false).filter(func(p):return p.playing)
		check(playing.is_empty(),"no test audio leakage")
	audio.stop(); check(not audio.running,"stop")
	print("FABLESTEAD_AUDIO_TEST checks=",checks," failures=",failures)
	audio.queue_free(); await process_frame
	quit(1 if failures else 0)
