# File: tests/TestPlatformEnvelope.gd
# DOCU: The bridge contract: every sample message the app's tests also read must be judged the same way here
# Last Updated At: 2026-11-11
# @author Tenkai
extends TestCase

const CONTRACT: String = "res://addons/platform_sdk/contract/envelopes.json"

func testValidSamplesPass() -> void:
	var samples: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CONTRACT))
	for m in samples.valid:
		checkEqual(PlatformEnvelope.problem(m), "", "valid sample refused: %s" % JSON.stringify(m))

func testInvalidSamplesFail() -> void:
	var samples: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CONTRACT))
	for m in samples.invalid:
		check(PlatformEnvelope.problem(m) != "", "invalid sample passed: %s" % JSON.stringify(m))

func testBuiltMessagesPass() -> void:
	checkEqual(PlatformEnvelope.problem(PlatformEnvelope.makeCall("1", "save", {"slot": "main", "data": {}})), "", "call")
	checkEqual(PlatformEnvelope.problem(PlatformEnvelope.okReply("1", "load", {"data": {}})), "", "ok reply")
	checkEqual(PlatformEnvelope.problem(PlatformEnvelope.errorReply("1", "load", "OFFLINE", "x")), "", "error reply")
	checkEqual(PlatformEnvelope.problem(PlatformEnvelope.makeEvent("paused")), "", "event")
