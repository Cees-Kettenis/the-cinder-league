extends RefCounted
## Reads peer addresses from the installed Tailscale client without blocking the lobby browser.

const TIMEOUT := 3000
const READ_SIZE := 65_536
const MAX_STATUS_SIZE := 4 * 1024 * 1024

var _process := {}
var _output := PackedByteArray()
var _deadline := 0

func start(now: int) -> void:
	if not _process.is_empty():
		return
	var binary := _cli_path()
	if binary.is_empty():
		return
	var arguments := PackedStringArray(["status", "--json"])
	if OS.get_name() == "macOS":
		# The app and CLI share an executable on macOS. Force CLI mode when launched from Godot.
		arguments = PackedStringArray(["TAILSCALE_BE_CLI=1", binary]) + arguments
		binary = "/usr/bin/env"
	_process = OS.execute_with_pipe(binary, arguments, false)
	_deadline = now + TIMEOUT

func poll(now: int) -> PackedStringArray:
	if _process.is_empty():
		return PackedStringArray()
	if now >= _deadline or _output.size() >= MAX_STATUS_SIZE:
		stop()
		return PackedStringArray()
	var running := OS.is_process_running(_process.pid)
	var stdout: FileAccess = _process.stdio
	var chunk := stdout.get_buffer(READ_SIZE)
	_output.append_array(chunk)
	# A short read while the process is running only means the pipe is empty for now.
	if running or chunk.size() == READ_SIZE:
		return PackedStringArray()
	var json := JSON.new()
	var addresses := peer_addresses(json.data) if json.parse(_output.get_string_from_utf8()) == OK else PackedStringArray()
	stop()
	return addresses

func stop() -> void:
	if not _process.is_empty() and OS.is_process_running(_process.pid):
		OS.kill(_process.pid)
	_process.clear()
	_output.clear()

static func peer_addresses(status: Variant) -> PackedStringArray:
	var addresses := PackedStringArray()
	if not status is Dictionary or status.get("BackendState") != "Running" or not status.get("Peer") is Dictionary:
		return addresses
	for peer in status.Peer.values():
		if not peer is Dictionary or peer.get("Online") == false or not peer.get("TailscaleIPs") is Array:
			continue
		for address in peer.TailscaleIPs:
			if address is String and address.is_valid_ip_address() and not address.contains(":"):
				addresses.append(address)
	return addresses

static func _cli_path() -> String:
	var candidates := PackedStringArray()
	var path_separator := ":"
	var binary := "tailscale"
	match OS.get_name():
		"Windows":
			path_separator = ";"
			binary = "tailscale.exe"
			candidates.append(OS.get_environment("ProgramFiles").path_join("Tailscale").path_join(binary))
		"macOS":
			candidates.append("/usr/local/bin/tailscale")
			candidates.append("/Applications/Tailscale.app/Contents/MacOS/Tailscale")
		"Linux":
			candidates.append("/usr/bin/tailscale")
		_:
			return ""
	for directory in OS.get_environment("PATH").split(path_separator, false):
		candidates.append(directory.path_join(binary))
	for candidate in candidates:
		if candidate.is_absolute_path() and FileAccess.file_exists(candidate):
			return candidate
	return ""
