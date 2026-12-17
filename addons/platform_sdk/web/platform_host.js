// File: addons/platform_sdk/web/platform_host.js
// DOCU: Goes on the page that hosts a Godot game, before the engine starts (SDK build step 2).
// It gives WebBridge.gd one object, window.platformHost:
//   send(json)      the game's call, as JSON text -> window.ReactNativeWebView.postMessage(json) inside the app
//   listen(cb)      WebBridge.gd registers its callback; anything that arrived earlier is handed over then
//   receive(json)   the app's reply or event, as JSON text; the app injects `window.platformHost.receive("...")`
// Outside the app (a desktop browser), a test shim can set window.ReactNativeWebView itself.
// Last Updated At: 2026-11-11
// @author Tenkai
(function () {
	'use strict';

	const waiting = []; // replies and events that came before the game listened
	let listener = null;

	window.platformHost = {
		send(json) {
			const app = window.ReactNativeWebView;
			if (!app) {
				console.warn('platformHost: no app to send to (window.ReactNativeWebView is missing)', json);
				return;
			}
			app.postMessage(json);
		},

		listen(callback) {
			listener = callback;
			while (waiting.length) {
				listener(waiting.shift());
			}
		},

		receive(json) {
			if (typeof json !== 'string') {
				json = JSON.stringify(json);
			}
			if (listener) {
				listener(json);
			} else {
				waiting.push(json);
			}
		},
	};
})();
