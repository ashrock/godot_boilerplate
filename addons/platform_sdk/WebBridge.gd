# File: addons/platform_sdk/WebBridge.gd
# DOCU: The bridge in a web export (SDK build step 2). Talks to `window.platformHost`, which platform_host.js puts on
# the host page: calls go out as JSON text through platformHost.send(), and replies and app events come back
# through the callback registered with platformHost.listen(). The page forwards to the app
# (window.ReactNativeWebView) or, on a desktop browser, to a test shim.
# Last Updated At: 2026-11-11
# @author Tenkai
class_name WebBridge
extends PlatformBridge

const HOST_OBJECT: String = "platformHost"

var _host: JavaScriptObject
var _callback: JavaScriptObject  # kept here: JavaScript only holds a weak link, so a dropped one stops replies

# DOCU: Whether this export runs on a page that has platform_host.js
# @return: bool
# Last Updated At: 2026-11-11
# @author Tenkai
static func isAvailable() -> bool:
	return OS.has_feature("web") and JavaScriptBridge.get_interface(HOST_OBJECT) != null

# DOCU: Connect to the host page
# Last Updated At: 2026-11-11
# @author Tenkai
func _init() -> void:
	_host = JavaScriptBridge.get_interface(HOST_OBJECT)
	_callback = JavaScriptBridge.create_callback(_onJs)
	_host.listen(_callback)

# DOCU: Send one message to the app, as JSON text
# @param message: Dictionary - a call made by PlatformEnvelope.makeCall()
# Last Updated At: 2026-11-11
# @author Tenkai
func send(message: Dictionary) -> void:
	_host.send(JSON.stringify(message))

# ==================== PRIVATE HELPERS ====================
func _onJs(args: Array) -> void:
	var message := PlatformEnvelope.fromJson(str(args[0]) if args.size() > 0 else "")
	if message.is_empty():
		push_warning("WebBridge: the page sent something that isn't a JSON object")
		return
	received.emit(message)
