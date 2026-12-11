extends "res://tests/e2e/overhaul_e2e_base.gd"
## E2E test suite verifying the built-in imagegen + Codex CLI hand-drawn player
## walk sheet, SpriteFrames animations, runtime directional gait switching, and F8 toggle.

const HANDDRAWN_SHEET_PATH := "res://assets/sprites_handdrawn/player/player_handdrawn_walk_sheet.png"
const HANDDRAWN_FRAMES_PATH := "res://assets/sprites_handdrawn/player/player_handdrawn_sprite_frames.tres"


func _ready() -> void:
	init_suite("test_handdrawn_player_anim")
	await _run_hd01_sheet_integrity()
	await _run_hd02_sprite_frames_contract()
	await _run_hd03_live_gameplay_motion()
	finish_overhaul_suite()


func _run_hd01_sheet_integrity() -> void:
	begin_case("HD-01", "Hand-drawn 7x4 walk sheet has 1792x1024 dimensions, 0 magenta bleed, and genuine per-frame motion")
	var tex := ResourceLoader.load(HANDDRAWN_SHEET_PATH) as Texture2D
	expect_true(tex != null, "Hand-drawn sheet texture loads")
	if tex != null:
		var img := tex.get_image()
		expect_true(img != null, "Texture Image accessible")
		if img != null:
			expect_eq(img.get_width(), 1792, "Sheet width == 1792 (7x256)")
			expect_eq(img.get_height(), 1024, "Sheet height == 1024 (4x256)")

			var pink_count := 0
			var w := img.get_width()
			var h := img.get_height()
			for y in range(h):
				for x in range(w):
					var c := img.get_pixel(x, y)
					if c.a >= 0.06 and minf(c.r, c.b) - c.g > 0.08:
						pink_count += 1
			expect_eq(pink_count, 0, "Zero magenta halo/spill pixels across full sheet")

			var dirs := ["down", "left", "right", "up"]
			for row in range(4):
				var cells: Array[Image] = []
				var bboxes: Array[Rect2i] = []
				for col in range(7):
					var cell := img.get_region(Rect2i(col * 256, row * 256, 256, 256))
					var bbox := _opaque_bbox(cell)
					expect_true(bbox.size.x > 40 and bbox.size.y > 160, "%s col %d occupies valid bounds (%s)" % [dirs[row], col, str(bbox)])
					expect_true(bbox.position.x >= 1 and bbox.position.y >= 1 and bbox.end.x <= 255 and bbox.end.y <= 255,
						"%s col %d avoids cell border clipping (%s)" % [dirs[row], col, str(bbox)])
					cells.append(cell)
					bboxes.append(bbox)
				var idle_head_w := _band_span_x(cells[0], bboxes[0].position.y, bboxes[0].position.y + int(round(0.36 * float(bboxes[0].size.y))))
				var idle_leg_w := _band_span_x(cells[0], bboxes[0].position.y + int(round(0.67 * float(bboxes[0].size.y))), bboxes[0].end.y)
				for col in range(1, 7):
					var walk_head_w := _band_span_x(cells[col], bboxes[col].position.y, bboxes[col].position.y + int(round(0.36 * float(bboxes[col].size.y))))
					var head_ratio := float(walk_head_w) / maxf(1.0, float(idle_head_w))
					expect_true(head_ratio >= 0.94 and head_ratio <= 1.06,
						"%s col %d head width matches idle (ratio=%.3f, %d/%d)" % [dirs[row], col, head_ratio, walk_head_w, idle_head_w])
					if row == 1 or row == 2:
						var walk_leg_w := _band_span_x(cells[col], bboxes[col].position.y + int(round(0.67 * float(bboxes[col].size.y))), bboxes[col].end.y)
						var leg_ratio := float(walk_leg_w) / maxf(1.0, float(idle_leg_w))
						expect_true(leg_ratio <= 1.68,
							"%s col %d side stride stays gentle (ratio=%.3f, %d/%d)" % [dirs[row], col, leg_ratio, walk_leg_w, idle_leg_w])
				# Verify adjacent walk frames (1..6) genuinely differ
				for col in range(1, 7):
					var nxt := col + 1 if col < 6 else 1
					var diff := _mean_pixel_delta(cells[col], cells[nxt])
					expect_true(diff > 0.005, "%s walk frame %d->%d has non-zero motion delta (%.4f)" % [dirs[row], col, nxt, diff])
				# Enforce right-facing biomechanical leg alternation & anti-shungai arm swing
				if row == 2:
					var d_f1 := _trouser_front_minus_rear_luma(cells[1], bboxes[1])
					var d_f3 := _trouser_front_minus_rear_luma(cells[3], bboxes[3])
					var d_f4 := _trouser_front_minus_rear_luma(cells[4], bboxes[4])
					var d_f6 := _trouser_front_minus_rear_luma(cells[6], bboxes[6])
					expect_true(d_f1 > 2.0, "right F1 NEAR bright leg forward (dL=%.2f)" % d_f1)
					expect_true(d_f3 < -2.0, "right F3 FAR dark leg swinging forward (dL=%.2f)" % d_f3)
					expect_true(d_f4 < -2.0, "right F4 FAR dark leg forward / zero shungai (dL=%.2f)" % d_f4)
					expect_true(d_f6 > 2.0, "right F6 NEAR bright leg swinging forward (dL=%.2f)" % d_f6)
					var hx_f1 := _arm_skin_cx(cells[1], bboxes[1])
					var hx_f4 := _arm_skin_cx(cells[4], bboxes[4])
					expect_true(hx_f4 - hx_f1 >= 6.0, "right F1->F4 opposite arm swing (%.2f -> %.2f)" % [hx_f1, hx_f4])
	await get_tree().process_frame
	end_case()


func _run_hd02_sprite_frames_contract() -> void:
	begin_case("HD-02", "player_handdrawn_sprite_frames.tres exposes 4-dir idle/walk/run animations")
	var sf := ResourceLoader.load(HANDDRAWN_FRAMES_PATH) as SpriteFrames
	expect_true(sf != null, "Hand-drawn SpriteFrames loads")
	if sf != null:
		for d in ["down", "left", "right", "up"]:
			var idle_name := StringName("idle_" + d)
			var walk_name := StringName("walk_" + d)
			var run_name := StringName("run_" + d)
			expect_true(sf.has_animation(idle_name), "Has animation %s" % idle_name)
			expect_true(sf.has_animation(walk_name), "Has animation %s" % walk_name)
			expect_true(sf.has_animation(run_name), "Has animation %s" % run_name)
			if sf.has_animation(idle_name):
				expect_eq(sf.get_frame_count(idle_name), 1, "%s has 1 frame" % idle_name)
			if sf.has_animation(walk_name):
				expect_eq(sf.get_frame_count(walk_name), 6, "%s has 6 frames" % walk_name)
				expect_true(sf.get_animation_loop(walk_name), "%s loops" % walk_name)
			if sf.has_animation(run_name):
				expect_eq(sf.get_frame_count(run_name), 6, "%s has 6 frames" % run_name)
				expect_true(sf.get_animation_loop(run_name), "%s loops" % run_name)
	await get_tree().process_frame
	end_case()


func _run_hd03_live_gameplay_motion() -> void:
	begin_case("HD-03", "Hand-drawn player walks & runs smoothly in live HomeYard and toggles cleanly via F8")
	var boot := await boot_story_main(true)
	var main_node := boot.get("main", null) as Node
	expect_true(main_node != null, "Main scene booted")
	if main_node == null:
		end_case()
		return

	var yard := await switch_map(main_node, "home_yard", "default")
	expect_true(yard != null, "Switched to home_yard")
	if yard != null:
		var player := yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D
		expect_true(player != null, "Player node exists in home_yard")
		if player != null:
			player.global_position = Vector2(560.0, 420.0)
			player.call("set_handdrawn_skin", true)
			await get_tree().process_frame
			var anim := player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
			expect_true(anim != null, "AnimatedSprite2D exists")
			expect_true(bool(player.get("use_handdrawn_skin")), "use_handdrawn_skin == true")
			if anim != null:
				expect_true(anim.scale.is_equal_approx(Vector2(0.5, 0.5)), "Scale stays 0.5x")
				expect_eq(int(anim.texture_filter), int(CanvasItem.TEXTURE_FILTER_LINEAR), "Hand-drawn texture_filter == LINEAR")

			var move_tests := [
				{"action": "move_down", "dir": "down"},
				{"action": "move_right", "dir": "right"},
				{"action": "move_left", "dir": "left"},
				{"action": "move_up", "dir": "up"},
			]
			for item in move_tests:
				var act := str(item["action"])
				var d := str(item["dir"])
				var p0 := player.global_position
				var seen_frames := {}
				Input.action_press(act)
				for _i in range(28):
					await get_tree().physics_frame
					await get_tree().process_frame
					if anim != null:
						seen_frames[anim.frame] = true
				Input.action_release(act)
				await get_tree().physics_frame
				var disp := player.global_position.distance_to(p0)
				expect_true(disp > 25.0, "Walk %s moved %.1fpx (>25px)" % [d, disp])
				expect_eq(str(player.get("facing_dir")), d, "facing_dir == %s" % d)
				expect_true(seen_frames.size() >= 2, "Walk %s cycled >= 2 animation frames (saw %d)" % [d, seen_frames.size()])
				await get_tree().physics_frame
				await get_tree().process_frame
				if anim != null:
					expect_eq(String(anim.animation), "idle_" + d, "Stopped -> idle_%s" % d)

			# Test sprint animation (`run_right`)
			Input.action_press("sprint")
			Input.action_press("move_right")
			for _i in range(12):
				await get_tree().physics_frame
				await get_tree().process_frame
			if anim != null:
				expect_eq(String(anim.animation), "run_right", "Sprint plays run_right")
			Input.action_release("move_right")
			Input.action_release("sprint")
			await get_tree().physics_frame
			await get_tree().process_frame

			# Test F8 toggle back to pixel skin cleanly
			await send_key(KEY_F8, 1)
			await get_tree().process_frame
			expect_true(not bool(player.get("use_handdrawn_skin")), "F8 toggles back to pixel skin")
			if anim != null:
				expect_eq(int(anim.texture_filter), int(CanvasItem.TEXTURE_FILTER_PARENT_NODE), "Pixel filter restored")

	release_all_overhaul_actions()
	remove_child(main_node)
	main_node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	end_case()


func _opaque_bbox(im: Image) -> Rect2i:
	var x0 := 9999
	var y0 := 9999
	var x1 := -1
	var y1 := -1
	for y in range(im.get_height()):
		for x in range(im.get_width()):
			if im.get_pixel(x, y).a > 0.08:
				x0 = mini(x0, x)
				y0 = mini(y0, y)
				x1 = maxi(x1, x)
				y1 = maxi(y1, y)
	if x1 < x0:
		return Rect2i()
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)


func _band_span_x(im: Image, y_start: int, y_end: int) -> int:
	var x0 := 9999
	var x1 := -1
	var ys := maxi(0, y_start)
	var ye := mini(im.get_height(), y_end)
	for y in range(ys, ye):
		for x in range(im.get_width()):
			if im.get_pixel(x, y).a > 0.16:
				x0 = mini(x0, x)
				x1 = maxi(x1, x)
	if x1 < x0:
		return 0
	return x1 - x0 + 1


func _trouser_front_minus_rear_luma(im: Image, bbox: Rect2i) -> float:
	var y_lo := maxi(0, bbox.position.y + int(round(0.63 * float(bbox.size.y))))
	var y_hi := mini(im.get_height(), bbox.position.y + int(round(0.84 * float(bbox.size.y))))
	var pts_x: Array[int] = []
	var pts_lum: Array[float] = []
	var sum_x := 0.0
	for y in range(y_lo, y_hi):
		for x in range(im.get_width()):
			var col := im.get_pixel(x, y)
			if col.a < 0.5:
				continue
			var is_skin := (col.r > col.g + 0.047) and (col.r > col.b + 0.118)
			var span := maxf(col.r, maxf(col.g, col.b)) - minf(col.r, minf(col.g, col.b))
			if not is_skin and col.r >= col.b and span < 0.216:
				var lum := (0.2126 * col.r + 0.7152 * col.g + 0.0722 * col.b) * 255.0
				pts_x.append(x)
				pts_lum.append(lum)
				sum_x += float(x)
	if pts_x.is_empty():
		return 0.0
	var cx := sum_x / float(pts_x.size())
	var f_sum := 0.0
	var f_cnt := 0
	var r_sum := 0.0
	var r_cnt := 0
	for i in range(pts_x.size()):
		var px := float(pts_x[i])
		if px > cx + 1.0:
			f_sum += pts_lum[i]
			f_cnt += 1
		elif px < cx - 1.0:
			r_sum += pts_lum[i]
			r_cnt += 1
	if f_cnt == 0 or r_cnt == 0:
		return 0.0
	return (f_sum / float(f_cnt)) - (r_sum / float(r_cnt))


func _arm_skin_cx(im: Image, bbox: Rect2i) -> float:
	var y_lo := maxi(0, bbox.position.y + int(round(0.48 * float(bbox.size.y))))
	var y_hi := mini(im.get_height(), bbox.position.y + int(round(0.72 * float(bbox.size.y))))
	var sum_x := 0.0
	var cnt := 0
	for y in range(y_lo, y_hi):
		for x in range(im.get_width()):
			var col := im.get_pixel(x, y)
			if col.a >= 0.5 and (col.r > col.g + 0.047) and (col.r > col.b + 0.118):
				sum_x += float(x)
				cnt += 1
	if cnt == 0:
		return 0.0
	return sum_x / float(cnt)


func _mean_pixel_delta(a: Image, b: Image) -> float:
	var step := 4
	var sum := 0.0
	var count := 0
	for y in range(0, a.get_height(), step):
		for x in range(0, a.get_width(), step):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			sum += (absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) + absf(ca.a - cb.a)) * 0.25
			count += 1
	return sum / maxf(1.0, float(count))
