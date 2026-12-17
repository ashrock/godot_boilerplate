# File: tests/TestPlatform.gd
# DOCU: Every Platform call against the mock bridge, happy and unhappy paths, with no app
# Last Updated At: 2026-11-11
# @author Tenkai
extends TestCase

func testFirstCallStartsTheSession() -> void:
	var mock := MockBridge.new()
	mock.safe_area = {"top": 88, "bottom": 34, "left": 0, "right": 0}
	var sdk := _sdk(mock)
	checkEqual(await sdk.load("main"), {}, "nothing saved yet")
	check(sdk.session != null, "load() started the session")
	checkEqual(mock.sent[0].type, "init", "init went first")
	checkEqual(sdk.session.safe_top, 88.0, "safe area read")
	checkEqual(mock.sent.filter(func(m): return m.type == "init").size(), 1, "init sent once")
	sdk.queue_free()

func testSaveAndLoad() -> void:
	var sdk := _sdk(MockBridge.new())
	check(await sdk.save("main", {"level": 3, "name": "Ana"}), "saved")
	checkEqual(await sdk.load("main"), {"level": 3.0, "name": "Ana"}, "loaded (numbers come back as floats)")
	sdk.queue_free()

func testSaveOver64KbIsRefusedLocally() -> void:
	var mock := MockBridge.new()
	var sdk := _sdk(mock)
	await sdk.init()
	var big := {"blob": "x".repeat(PlatformSdk.SAVE_CAP_BYTES)}
	check(not await sdk.save("main", big), "refused")
	checkEqual(sdk.last_error.code, "INVALID", "error code")
	checkEqual(mock.sent.filter(func(m): return m.type == "save").size(), 0, "never sent to the app")
	sdk.queue_free()

func testPlayerNeedsConsent() -> void:
	var mock := MockBridge.new()
	var sdk := _sdk(mock)
	var player: PlatformPlayer = await sdk.getPlayer()
	checkEqual(player.display_name, "Sample Player", "profile shared")
	mock.consent = false
	check(await sdk.getPlayer() == null, "no profile without consent")
	checkEqual(sdk.last_error.code, "NOT_ALLOWED", "error code")
	sdk.queue_free()

func testScoresPurchasesAndShare() -> void:
	var mock := MockBridge.new()
	var sdk := _sdk(mock)
	checkEqual(await sdk.submitScore("high_score", 50), 1, "first score ranks 1")
	checkEqual(await sdk.submitScore("high_score", 20), 2, "lower score ranks 2")
	check(await sdk.purchase("coins_100"), "purchase granted")
	mock.purchase_cancelled = true
	check(not await sdk.purchase("coins_100"), "cancelled purchase")
	checkEqual(sdk.last_error.code, "CANCELLED", "cancel code")
	check(await sdk.share("TKC1:abc"), "shared")
	mock.share_cancelled = true
	check(not await sdk.share("TKC1:abc"), "share cancelled")
	sdk.queue_free()

func testFailuresReachLastError() -> void:
	var mock := MockBridge.new()
	var sdk := _sdk(mock)
	mock.fail_next = {"load": "OFFLINE"}
	checkEqual(await sdk.load("main"), {}, "empty on failure")
	checkEqual(sdk.last_error.code, "OFFLINE", "error code")
	sdk.queue_free()

func testNoReplyTimesOut() -> void:
	var mock := MockBridge.new()
	var sdk := _sdk(mock)
	await sdk.init()
	sdk.timeout_seconds = 0.1
	mock.silent = ["load"]
	checkEqual(await sdk.load("main"), {}, "empty on timeout")
	checkEqual(sdk.last_error.code, "TIMEOUT", "error code")
	sdk.queue_free()

func testCallsThatWaitForThePlayerGetLonger() -> void:
	var mock := MockBridge.new()
	var sdk := _sdk(mock)
	await sdk.init()
	sdk.timeout_seconds = 0.05
	sdk.player_timeout_seconds = 0.4
	mock.silent = ["share", "load"]
	var started := Time.get_ticks_msec()
	checkEqual(await sdk.load("main"), {}, "load times out")
	check(Time.get_ticks_msec() - started < 300, "load gave up at the short limit")
	started = Time.get_ticks_msec()
	check(not await sdk.share("x"), "an unanswered share fails")
	checkEqual(sdk.last_error.code, "TIMEOUT", "as a timeout")
	check(Time.get_ticks_msec() - started >= 380, "share waited for the player limit, not the short one")
	sdk.queue_free()

func testFireAndForgetCalls() -> void:
	var mock := MockBridge.new()
	var sdk := _sdk(mock)
	await sdk.init()
	sdk.track("level_complete", {"level": 3})
	sdk.exit({"score": 120})
	checkEqual(mock.tracked, [{"event": "level_complete", "props": {"level": 3}}], "tracked")
	checkEqual(mock.exit_result, {"score": 120}, "exit result handed over")
	sdk.queue_free()

func testAppEventsBecomeSignals() -> void:
	var mock := MockBridge.new()
	var sdk := _sdk(mock)
	var heard: Array[String] = []
	sdk.paused.connect(func(): heard.append("paused"))
	sdk.resumed.connect(func(): heard.append("resumed"))
	sdk.back_requested.connect(func(): heard.append("back"))
	for event in ["paused", "resumed", "back_requested"]:
		mock.sendEvent(event)
	mock.received.emit({"v": 1, "type": "crashed"})  # not a known event: ignored with a warning
	checkEqual(heard, ["paused", "resumed", "back"], "signals in order")
	sdk.queue_free()

# A Platform on its own, in the tree (for the timeout timer), with the given bridge
func _sdk(bridge: PlatformBridge) -> PlatformSdk:
	var sdk := PlatformSdk.new()
	sdk.useBridge(bridge)
	tree.root.add_child(sdk)
	return sdk
