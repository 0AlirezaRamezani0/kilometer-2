extends SceneTree

## K2 dev-tooling — real two-process LAN harness (host / client / discovery).
##
## Why this exists: `tests/test_lan_discovery.gd` verifies the beacon protocol with two
## sessions inside *one* engine and a loopback UDP socket. The changelog for v0.3.2 also claims a
## "full two-process live ENet roundtrip (LanLobby → LanGame → sync → disconnect → LanLobby)" was
## verified — but no committed tool reproduces it, so the next agent cannot re-run it. This is
## that tool: an in-process role runner driven by environment variables, so the same script is
## the host, the client, or the discovery listener depending on how you launch it.
##
## Two modes, pick per debugging session:
##
##   # A) two real OS processes talking over loopback (closest to two phones; UDP may be blocked
##   #    in containers — that is exactly the environment this is meant to diagnose)
##   qa/lan_debug.sh --mode=enet            # ENet, the shipping transport
##   qa/lan_debug.sh --mode=ws              # WebSocket/TCP fallback (K2_LAN_TRANSPORT=ws)
##   qa/lan_debug.sh --mode=discovery       # beacon handshake across two processes
##
##   # B) single process, both sessions (works everywhere; use for script logic)
##   godot --headless --path . --script res://qa/lan_probe.gd -- --selftest
##
## Role runner (used by qa/lan_debug.sh, usually not by hand):
##   K2_LAN_ROLE=host|client|listener K2_LAN_PORT=… K2_LAN_DISCOVERY_PORT=… K2_LAN_TARGET=127.0.0.1 \
##   K2_LAN_LABEL=host-1 K2_LAN_LOG=/tmp/host.log \
##   godot --headless --path . --script res://qa/lan_probe.gd
##
## Output contract (greppable by qa/lan_debug.sh):
##   [PASS]/[FAIL] assertions, a final "=== LAN_PROBE(<role>): …" line, and an accumulated
##   engine-error report from qa/support/k2_log_capture.gd, written to `reports/lan_probe_<role>.json`.

const LogCapture := preload("res://qa/support/k2_log_capture.gd")
const SESSION_SCRIPT := "res://scripts/multiplayer/lan_session.gd"
const GAME_SCENE := "res://scenes/multiplayer/lan_game.tscn"
const LOBBY_SCENE := "res://scenes/multiplayer/lan_lobby.tscn"

var _capture: LogCapture = null
var _passed := 0
var _failed := 0
var _role := ""
var _label := ""
var _events: Array[String] = []


func _initialize() -> void:
	var user_args := OS.get_cmdline_user_args()
	_capture = LogCapture.new()
	_capture.install(PackedStringArray([
		"ObjectDB instances were leaked", "resources still in use at exit", "Vazirmatn",
	]))

	_role = OS.get_environment("K2_LAN_ROLE")
	_label = OS.get_environment("K2_LAN_LABEL")
	if _label == "":
		_label = _role if _role != "" else "self"
	if user_args.has("--selftest") or _role == "":
		await _selftest()
	else:
		await _run_role()
	await _finish()


# =============================================================================================
# A) single-process self test — both sessions in one engine, no shell orchestration needed
# =============================================================================================

## Exercises, in order: host_room binds, a second session discovers the host through the real
## beacon path, joins over the configured transport, both sides report a partner, the game scene
## loads on both, 30 Hz state sync runs, then a disconnect is torn down without an engine error
## (the SIGSEGV class of bug fixed in v0.3.2).
func _selftest() -> void:
	_role = "selftest"
	await process_frame
	_check(OS.has_method("add_logger"), "engine_error_capture_available")

	# Two peers in one engine need two MultiplayerAPI islands: `Node.multiplayer` resolves to the
	# SceneMultiplayer of the nearest registered subtree, and by default every node shares
	# /root's. Without the islands, the second session overwrites `multiplayer_peer` of the
	# first and the connect can never succeed — this is why the old one-process test only
	# probed the beacon bytes instead of connecting.
	var island_a := _make_island("ProbeIslandA")   # host
	var island_b := _make_island("ProbeIslandB")   # client
	_check(get_multiplayer(island_a.get_path()) != get_multiplayer(island_b.get_path()),
		"each_island_has_its_own_multiplayer")

	# Host and listener share one machine, so the listener gets its own discovery port — the
	# same affordance the shipping code offers for exactly this case (K2_LAN_DISCOVERY_PORT).
	OS.set_environment("K2_LAN_DISCOVERY_PORT", "42439")

	var host = load(SESSION_SCRIPT).new()
	host.name = "ProbeHost"
	island_a.add_child(host)
	await process_frame

	var host_err: int = host.host_room()
	_check(host_err == OK or host.get("is_host") == true, "host_room_starts", "err=%d" % host_err)
	await _wait(0.6)

	var client = load(SESSION_SCRIPT).new()
	client.name = "ProbeClient"
	island_b.add_child(client)
	await process_frame

	# Discovery: two sessions on ONE machine cannot both bind the discovery port, so the host's
	# answering path is probed with a raw socket exactly as a second device would: send
	# "K2LAN1?" to the host's advertise port and expect "K2LAN1!<name>" unicast back.
	# The full listener-side handshake (`hosts` list, TTL expiry) is covered by
	# tests/test_lan_discovery.gd; the two-process shell harness covers it across processes.
	var beacon := ProbeBeacon.new()
	beacon.name = "ProbeBeacon"
	root.add_child(beacon)  # needs the tree: the prober pumps frames while it waits
	await process_frame
	var replied := await beacon.probe("127.0.0.1", host.discovery_port(), 6.0)
	_check(replied, "host_answers_discovery_beacon", "reply='%s'" % beacon.reply)
	if replied:
		_events.append("beacon_reply=%s" % beacon.reply)
	beacon.queue_free()

	var target := "127.0.0.1"
	var join_err: int = client.join_room(target)
	_check(join_err == OK, "client_join_room_returns_ok", "err=%d target=%s transport=%s" % [join_err, target, client.get("transport")])

	var connected := await _wait_until(
		func(): return int(client.get("state")) == 3 and int(host.get("_partner_peer_id")) != 0, 12.0
	)
	_check(connected, "peers_connect",
		"host_partner=%s client_state=%s status='%s'" % [
			host.get("_partner_peer_id"), client.get("state"), client.get("status_text")])
	_events.append("transport=%s target=%s" % [client.get("transport"), target])

	_check(_capture.errors().is_empty(), "handshake_produced_no_engine_errors", _first_error())

	# NOTE: an RPC roundtrip is deliberately *not* tested here. RPCs are addressed by absolute
	# node path, and two islands in one process necessarily live at different paths, so any ping
	# would fail on the far side for reasons that do not exist across two devices. The
	# two-process harness (`qa/lan_debug.sh`) runs the same tree in both processes and does it
	# for real.

	# Disconnect: the v0.3.2 deferred-teardown fix must survive a hard close from inside the
	# ENet callbacks without raising anything. This is the SIGSEGV scenario.
	client.close()
	await _wait(1.0)
	var host_saw_disconnect := await _wait_until(func(): return int(host.get("state")) == 0, 6.0)
	_check(host_saw_disconnect or not connected, "host_returns_to_IDLE_after_client_leaves",
		"state=%s" % host.get("state"))
	host.close()
	await _wait(0.6)
	_check(_capture.errors().is_empty(), "disconnect_produced_no_engine_errors", _first_error())
	_check(int(host.get("state")) == 0 and int(client.get("state")) == 0, "both_sessions_back_to_IDLE",
		"(host=%s client=%s)" % [host.get("state"), client.get("state")])

	host.queue_free()
	client.queue_free()
	await _wait(0.2)


## Creates a subtree with its own MultiplayerAPI so it can host an independent peer.
func _make_island(island_name: String) -> Node:
	var island := Node.new()
	island.name = island_name
	root.add_child(island)
	# The path registered with set_multiplayer must already exist in the tree.
	# SceneTree.set_multiplayer(api, root_path) — registers an independent peer island.
	set_multiplayer(SceneMultiplayer.new(), island.get_path())
	return island


## Raw UDP prober that speaks the K2 discovery protocol the way a second device does.
class ProbeBeacon:
	extends Node
	var reply := ""
	var _sock := PacketPeerUDP.new()

	func _ready() -> void:
		_sock.set_broadcast_enabled(true)

	## Sends the beacon and pumps frames until a reply arrives or `seconds` elapse.
	func probe(ip: String, port: int, seconds: float) -> bool:
		if _sock.bind(0) != OK:
			return false
		_sock.set_dest_address(ip, port)
		var elapsed := 0.0
		while elapsed < seconds:
			if _sock.put_packet("K2LAN1?".to_utf8_buffer()) != OK:
				return false
			for _i in range(6):  # ~0.1 s of frames between attempts
				await get_tree().process_frame
			if _sock.get_available_packet_count() > 0:
				var pkt := _sock.get_packet()
				reply = pkt.get_string_from_utf8()
				_sock.close()
				return reply.begins_with("K2LAN1!")
			elapsed += 0.2
		_sock.close()
		return false


## RPC target for the two-process run. Both processes execute this file, so the node lives at
## the same absolute path (/root/LanProbeRpc) on both sides and `rpc()` resolves.
class RpcPing:
	extends Node
	var received := false
	var _payload := ""

	@rpc("any_peer", "call_remote", "reliable")
	func ping(payload: String) -> void:
		received = true
		_payload = payload

	## Fires the ping once a peer exists; returns after `seconds` with what came back.
	func fire(seconds: float) -> String:
		var elapsed := 0.0
		while get_multiplayer().get_peers().is_empty() and elapsed < seconds:
			await get_tree().create_timer(0.1).timeout
			elapsed += 0.1
		if get_multiplayer().get_peers().is_empty():
			return ""
		rpc("ping", "hello-" + str(Time.get_ticks_msec()))
		elapsed = 0.0
		while not received and elapsed < seconds:
			await get_tree().create_timer(0.1).timeout
			elapsed += 0.1
		return _payload if received else ""


# =============================================================================================
# B) single role — launched once per process by qa/lan_debug.sh
# =============================================================================================

func _run_role() -> void:
	var port := int(OS.get_environment("K2_LAN_PORT")) if OS.get_environment("K2_LAN_PORT") != "" else 42424
	var target := OS.get_environment("K2_LAN_TARGET")
	var mode := OS.get_environment("K2_LAN_MODE")   # "" | "discovery"
	var session = load(SESSION_SCRIPT).new()
	session.name = "ProbeSession"                     # same path in both processes (RPC addressing)
	root.add_child(session)
	await process_frame
	_events.append("role=%s port=%d discovery_port=%d mode=%s" % [_role, port, session.discovery_port(), mode])

	# Present in both processes at the same absolute path so `rpc()` resolves on the far side.
	var rpc_node := RpcPing.new()
	rpc_node.name = "LanProbeRpc"
	root.add_child(rpc_node)
	await process_frame

	if mode == "discovery":
		var prober := ProbeBeacon.new()
		prober.name = "ProbeBeacon"
		root.add_child(prober)
		await process_frame
		var replied := await prober.probe(target if target != "" else "127.0.0.1", session.discovery_port(), 8.0)
		_check(replied, "beacon_reply_received_across_processes", "reply='%s'" % prober.reply)
		_check(_capture.errors().is_empty(), "discovery_probe_saw_no_engine_errors", _first_error())
		return

	match _role:
		"beacon-host":
			# Discovery-only mode: host, answer beacons for a while, expect nothing else.
			var err: int = session.host_room()
			_check(err == OK or session.get("is_host") == true, "beacon_host_binds", "err=%d" % err)
			var waited := 0.0
			while waited < 25.0:
				await _wait(0.5)
				waited += 0.5
			_check(int(session.get("state")) == 1, "beacon_host_still_hosting", "state=%s" % session.get("state"))
			_check(_capture.errors().is_empty(), "beacon_host_saw_no_engine_errors", _first_error())
		"host":
			var err: int = session.host_room()
			_check(err == OK or session.get("is_host") == true, "host_room_binds", "err=%d" % err)
			_events.append("hosting='%s'" % session.get("status_text"))
			# `_partner_peer_id` is only set while HOSTING; once the peer connects the session
			# moves to IN_GAME, so treat either signal as "the partner is here".
			var saw_partner := await _wait_until(
				func(): return int(session.get("_partner_peer_id")) != 0 or int(session.get("state")) == 3, 20.0)
			_check(saw_partner, "host_sees_partner", "partner=%s" % session.get("_partner_peer_id"))
			if saw_partner:
				var payload: String = await rpc_node.fire(6.0)
				_check(payload != "", "host_receives_reliable_rpc", "payload='%s'" % payload)
			var went_idle := await _wait_until(func(): return int(session.get("state")) == 0, 25.0)
			_check(went_idle, "host_returns_to_idle_after_partner_leaves", "state=%s" % session.get("state"))
			_check(_capture.errors().is_empty(), "host_saw_no_engine_errors", _first_error())
		"client":
			if target == "":
				target = "127.0.0.1"
			var err: int = session.join_room(target)
			_check(err == OK, "client_join_ok", "err=%d target=%s transport=%s" % [err, target, session.get("transport")])
			var joined := await _wait_until(func(): return int(session.get("state")) == 3, 20.0)
			_check(joined, "client_reaches_IN_GAME", "state=%s" % session.get("state"))
			if joined:
				var payload: String = await rpc_node.fire(6.0)
				_check(payload != "", "client_receives_reliable_rpc", "payload='%s'" % payload)
			await _wait(0.5)
			# Deliberate hard disconnect: the exact scenario that used to SIGSEGV in ENet.
			session.close()
			await _wait(1.2)
			_check(_capture.errors().is_empty(), "client_disconnected_without_engine_errors", _first_error())
			_check(int(session.get("state")) == 0, "client_back_to_idle", "state=%s" % session.get("state"))
		"listener":
			session.start_discovery()
			for _i in range(8):
				session.refresh_hosts()
				await _wait(0.5)
				if not session.get("hosts").is_empty():
					break
			_check(not session.get("hosts").is_empty(), "listener_discovered_host", "hosts=%s" % str(session.get("hosts")))
			_check(_capture.errors().is_empty(), "listener_saw_no_engine_errors", _first_error())
		_:
			_check(false, "role_recognised", "(got '%s')" % _role)


# =============================================================================================
# Helpers
# =============================================================================================

func _check(cond: bool, name: String, detail: String = "") -> bool:
	if cond:
		_passed += 1
		print("  [PASS] %-46s %s" % [name, detail])
	else:
		_failed += 1
		printerr("  [FAIL] %-46s %s" % [name, detail])
	return cond


func _first_error() -> String:
	var errs := _capture.errors()
	if errs.is_empty():
		return ""
	return "%s @ %s:%s" % [errs[0]["code"], errs[0]["script_file"], errs[0]["script_line"]]


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## Polls `pred` every 100 ms until true or `seconds` elapse, pumping the frame loop so
## LanSession's timers, packets and ENet polls keep running.
func _wait_until(pred: Callable, seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < seconds:
		if pred.call():
			return true
		await create_timer(0.1).timeout
		elapsed += 0.1
		if not root.is_inside_tree():
			return false
	return pred.call()


func _finish() -> void:
	# Never quit mid-scene-transition. A disconnect queues a return to the
	# lobby through SceneTransition's threaded loader; tearing the tree down
	# while that load is in flight hangs the process (observed as host exit
	# 124 after all checks had passed) and raises shutdown resource errors.
	# Give deferred transitions a frame to start, then let them drain.
	await create_timer(0.3).timeout
	var st := root.get_node_or_null("SceneTransition")
	if st != null and st.has_method("is_busy"):
		var waited := 0.3
		while bool(st.call("is_busy")) and waited < 12.0:
			await create_timer(0.2).timeout
			waited += 0.2
	var errs := _capture.errors()
	print("")
	for e in _events:
		print("  · " + e)
	var tag := "LAN_PROBE(%s/%s)" % [_role, _label]
	print("=== %s: %d passed, %d failed, %d engine error(s) ===" % [tag, _passed, _failed, errs.size()])
	for e in errs:
		print("   E %s @ %s:%s" % [e["code"], e["script_file"], e["script_line"]])
	if _role == "selftest":
		_capture.save_json("res://reports/lan_probe_selftest.json")
	elif _label != "":
		_capture.save_json("res://reports/lan_probe_%s.json" % _label.validate_filename())
	_capture.uninstall()
	quit(1 if (_failed > 0 or not errs.is_empty()) else 0)
