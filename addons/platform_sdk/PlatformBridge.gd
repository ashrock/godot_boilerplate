# File: addons/platform_sdk/PlatformBridge.gd
# DOCU: How messages travel between the game and the app. Platform sends calls through it and listens to
# `received` for replies and events. MockBridge answers in the editor and tests; WebBridge talks to the host
# page in a web export. Games never use a bridge directly.
# Last Updated At: 2026-11-11
# @author Tenkai
class_name PlatformBridge
extends RefCounted

signal received(message: Dictionary)

# DOCU: Send one message to the app
# @param _message: Dictionary - a call made by PlatformEnvelope.makeCall()
# Last Updated At: 2026-11-11
# @author Tenkai
func send(_message: Dictionary) -> void:
	push_error("PlatformBridge: send() is not implemented")
