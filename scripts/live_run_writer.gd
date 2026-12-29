extends RefCounted
## Асинхронная запись live-run: JSON.stringify → gzip → .tmp → rename.
##
## Payload собирается на главном потоке (ему нужен дерево сцены), а тяжёлая часть —
## сериализация ~1 МБ JSON, сжатие и файловый I/O — в фоновом потоке, чтобы чекпоинт
## раз в 15 с не давал кадровый хик. Финализация при выходе пишется синхронно.
##
## Члены объекта из фонового потока не мутируются: результат живёт локально и
## сообщается через print (потокобезопасно в Godot 4).

const WRITE_CHUNK := 65536
const GZIP_BUFFER := 1 << 20

var writes_started: int = 0
var writes_completed: int = 0
var last_error: String = ""

var _thread: Thread = null


func is_busy() -> bool:
	return _thread != null and _thread.is_alive()


## Ставит запись в фон. false — предыдущая ещё не завершилась, чекпоинт пропускается.
func write_async(payload: Dictionary, path: String) -> bool:
	if is_busy():
		return false
	_reap()
	writes_started += 1
	_thread = Thread.new()
	_thread.start(_thread_write.bind(payload, path))
	return true


## Синхронная запись: дожидается фоновой и пишет сама (финализация при выходе).
func write_sync(payload: Dictionary, path: String) -> bool:
	_reap()
	writes_started += 1
	last_error = _write(payload, path)
	return last_error == ""


func wait_idle() -> void:
	_reap()


func _reap() -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null


func _thread_write(payload: Dictionary, path: String) -> void:
	var err: String = _write(payload, path)
	if err == "":
		print("[LIVE] saved %s" % path)
	else:
		print("[LIVE] save failed: %s (%s)" % [path, err])


func _write(payload: Dictionary, path: String) -> String:
	var text: String = JSON.stringify(payload)
	var gz: PackedByteArray = gzip(text.to_utf8_buffer())
	if gz.is_empty() and not text.is_empty():
		return "gzip failed"
	var tmp_path: String = path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return "open failed: %s" % tmp_path
	f.store_buffer(gz)
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if DirAccess.rename_absolute(tmp_path, path) != OK:
		return "rename failed: %s -> %s" % [tmp_path, path]
	return ""


## gzip-поток, читаемый стандартным gzip (Python/OS). Шлём данные кусками, чтобы
## внутренний буфер StreamPeerGZIP не переполнялся на мегабайтных payload.
static func gzip(data: PackedByteArray) -> PackedByteArray:
	var peer := StreamPeerGZIP.new()
	if peer.start_compression(false, GZIP_BUFFER) != OK:
		return PackedByteArray()
	var out: PackedByteArray = PackedByteArray()
	var i: int = 0
	while i < data.size():
		var end: int = mini(i + WRITE_CHUNK, data.size())
		if peer.put_data(data.slice(i, end)) != OK:
			return PackedByteArray()
		out.append_array(_drain(peer))
		i = end
	if peer.finish() != OK:
		return PackedByteArray()
	out.append_array(_drain(peer))
	return out


static func _drain(peer: StreamPeerGZIP) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	while true:
		var avail: int = peer.get_available_bytes()
		if avail <= 0:
			break
		var res: Array = peer.get_data(avail)
		if int(res[0]) != OK:
			break
		var chunk: PackedByteArray = res[1] as PackedByteArray
		if chunk.is_empty():
			break
		out.append_array(chunk)
	return out
