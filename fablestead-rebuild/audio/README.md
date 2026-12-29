# Original village feedback
Five short procedural nonmusical PCM cues, 16,000 Hz signed 16-bit mono. No external audio, music, ambient loop, recording or microphone permission. Generated in memory (19,440 samples; 38,880 bytes) on the local node; three bounded AudioStreamPlayer voices, priority-based preemption and per-cue cooldown avoid click floods. No autoplay. Headless environments suppress all audio playback. There is no gameplay dependency.

## Integration
Create a single `VillageFeedback.new()` child from `res://audio/village_feedback.gd`. Explicit action results only:
- `play(&"click")`: tab or intentional action.
- `play(&"construct")`: successful real construction order.
- `play(&"blocked")`: invalid/insufficient action.
- `play(&"complete")`: successful completion/upgrade/transaction.
- `play(&"alert")`: actual threat transition, not every simulation frame.

Use `set_muted(bool)`, `set_volume(float)` (0–1, default 0.74), `set_paused(bool)`; `stop()` stops and clears cues. Returns false when throttled/unavailable/muted/paused/headless. Never gate simulation on the return value.

## Native verification
Godot 4.8 stable:
```
godot --headless --path fablestead-rebuild --script res://tests/audio_feedback_test.gd
```
56 checks, zero failures: exact native mono PCM sample counts, nonloop behavior, deterministic and distinct data, bounded levels and smooth endpoints; independent mute/volume/pause/stop, no headless audio leakage, native node teardown, voice selection/priority/oldest-tie behavior. Peak highest alert .117008 full scale, conservative three-voice bound .351024 full scale. No acoustic or real Android device claim; listen and check mix/latency on the actual device before production.
