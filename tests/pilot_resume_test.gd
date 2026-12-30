extends SceneTree

var failures: Array[String] = []
var test_save := "user://forge-resume-test-%s.json" % OS.get_process_id()
func expect(ok: bool, message: String):
	if not ok:
		failures.append(message)
		push_error(message)

func _initialize():
	call_deferred("run")

func run():
	if FileAccess.file_exists(test_save):
		DirAccess.remove_absolute(test_save)
	var scene = load("res://main.tscn")
	var workshop = scene.instantiate()
	workshop.save_path = test_save
	root.add_child(workshop)
	await process_frame
	workshop.action.pressed.emit()
	workshop.marker = 0.75
	workshop.action.pressed.emit()
	workshop.marker = 0.5
	workshop.action.pressed.emit()
	expect(workshop.stage == 2 and workshop.hits == 1, "Initial one-strike progression")
	var expected_gold: int = workshop.economy.gold
	var expected_score: float = workshop.score
	workshop.queue_free()
	await process_frame
	workshop = scene.instantiate()
	workshop.save_path = test_save
	root.add_child(workshop)
	await process_frame
	expect(workshop.stage == 2 and workshop.hits == 1, "Craft should resume after reopening")
	expect(workshop.economy.gold == expected_gold and is_equal_approx(workshop.score, expected_score), "Paid materials and accumulated quality should persist")
	if workshop.stage == 2:
		for i in range(4):
			workshop.marker = 0.5
			workshop.action.pressed.emit()
		workshop.marker = 0.25
		workshop.action.pressed.emit()
		workshop.marker = 0.5
		workshop.action.pressed.emit()
		expect(workshop.stage == 5 and workshop.item.quality == 100.0, "Craft should finish with correct quality")
		workshop.queue_free()
		await process_frame
		workshop = scene.instantiate()
		workshop.save_path = test_save
		root.add_child(workshop)
		await process_frame
		expect(workshop.stage == 5 and workshop.item.get("quality") == 100.0, "Finished item should survive reopening")
		if workshop.stage == 5:
			workshop.action.pressed.emit()
			expect(workshop.stage == 0 and workshop.economy.gold > expected_gold and workshop.economy.xp == 20, "Sale completes and rewards once")
			var final_gold = workshop.economy.gold
			workshop.queue_free()
			await process_frame
			workshop = scene.instantiate()
			workshop.save_path = test_save
			root.add_child(workshop)
			await process_frame
			expect(workshop.stage == 0 and workshop.economy.gold == final_gold and workshop.economy.xp == 20, "Sale cannot be repeated on reload")
	workshop.queue_free()
	await process_frame
	var legacy = FileAccess.open(test_save, FileAccess.WRITE)
	legacy.store_string(JSON.stringify({"gold": 222, "xp": 100, "upgrades": 2, "inventory": {}}))
	legacy.close()
	workshop = scene.instantiate()
	workshop.save_path = test_save
	root.add_child(workshop)
	await process_frame
	expect(workshop.stage == 0 and workshop.economy.gold == 222 and workshop.economy.xp == 100 and workshop.economy.upgrades == 2, "Legacy economy-only save remains readable")
	if FileAccess.file_exists(test_save):
		DirAccess.remove_absolute(test_save)
	print("Pilot resume failures: ", failures.size())
	quit(0 if failures.is_empty() else 1)
