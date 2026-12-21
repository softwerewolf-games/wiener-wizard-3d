extends MultiplayerPeerExtension

# Steam authenticates the connection. Only the host assigns Godot peer IDs.
const VERSION := 1
const HEADER := 12
enum { HELLO, ACK, DATA, READY, RETRY }
signal failed(reason:String)
signal password_requested(retry:bool)

var bridge
var server := false
var status := CONNECTION_DISCONNECTED
var uid := 0
var target := 0
var channel := 0
var transfer := TRANSFER_MODE_RELIABLE
var refuse := false
var active := {}
var pending := {}
var password := ""
var challenged := false
var outgoing := {}
var latest := {}
var queue := []

func setup(transport, hosting:bool):
	bridge = transport
	server = hosting
	uid = 1 if server else 0
	status = CONNECTION_CONNECTED if server else CONNECTION_CONNECTING

func _header(kind:int, number:int) -> PackedByteArray:
	var data := PackedByteArray([87,87,51,68,VERSION,kind,transfer,channel,0,0,0,0])
	data.encode_u32(8,number)
	return data

func _poll():
	if not bridge: return
	var reason:String = bridge.pump()
	if reason:
		failed.emit(reason)
		return
	var peers:PackedInt32Array = bridge.peers()
	for id in active.keys():
		if not peers.has(id): _lost(id)
	for id in pending.keys():
		if not peers.has(id): pending.erase(id)
	for id in peers:
		if server and not active.has(id):
			if not pending.has(id):
				if refuse or active.size()+pending.size()>=3:
					bridge.kick(id)
					continue
				pending[id] = Time.get_ticks_msec()
				var hello := _header(HELLO,id)
				hello[6] = int(not password.is_empty())
				bridge.send_bytes(id,hello,true)
			elif Time.get_ticks_msec()-pending[id]>35000:
				_disconnect_peer(id,false)
				continue
		for packet in bridge.receive(id):
			if not _accept(id,packet):
				if server: _disconnect_peer(id,false)
				else: failed.emit("Incompatible host. Use the same Wiener Wizard build.")
				break

func answer(value:String) -> bool:
	if server or not challenged or status!=CONNECTION_CONNECTING: return false
	var ack := _header(ACK,uid)
	ack.append_array(value.to_utf8_buffer())
	challenged = false
	return bridge.send_bytes(1,ack,true)

func _accept(id:int, packet:PackedByteArray) -> bool:
	if packet.size()<HEADER or packet.decode_u32(0)!=0x44335757 or packet[4]!=VERSION: return false
	var number := packet.decode_u32(8)
	match packet[5]:
		HELLO:
			if server or id!=1 or uid!=0 or number<2 or number>2147483647: return false
			uid = number
			challenged = true
			if packet[6]==0: return answer("")
			password_requested.emit(false)
		RETRY:
			if server or id!=1 or number!=uid or status!=CONNECTION_CONNECTING: return false
			challenged = true
			password_requested.emit(true)
		READY:
			if server or id!=1 or uid<2 or number!=uid or status!=CONNECTION_CONNECTING: return false
			status = CONNECTION_CONNECTED
			active[1] = true
			peer_connected.emit(1)
		ACK:
			if not server or number!=id or not pending.has(id) or packet.size()>HEADER+128: return false
			if packet.slice(HEADER)!=password.to_utf8_buffer():
				return bridge.send_bytes(id,_header(RETRY,id),true)
			if not bridge.send_bytes(id,_header(READY,id),true): return false
			pending.erase(id)
			active[id] = true
			peer_connected.emit(id)
		DATA:
			if not active.has(id): return true
			var mode := packet[6]
			var lane := packet[7]
			if mode>TRANSFER_MODE_RELIABLE or packet.size()<=HEADER: return false
			if mode==TRANSFER_MODE_UNRELIABLE_ORDERED:
				var key := Vector2i(id,lane)
				if number <= latest.get(key,-1): return true
				latest[key] = number
			queue.append([id,lane,mode,packet.slice(HEADER)])
		_: return false
	return true

func _put_packet_script(packet:PackedByteArray) -> Error:
	if not bridge or status!=CONNECTION_CONNECTED: return ERR_UNCONFIGURED
	if target>0 and not active.has(target): return ERR_DOES_NOT_EXIST
	if packet.size()>_get_max_packet_size(): return ERR_INVALID_DATA
	outgoing[channel] = outgoing.get(channel,0)+1
	var bytes := _header(DATA,outgoing[channel])
	bytes.append_array(packet)
	var result := OK
	for id in active:
		if target>0 and target!=id or target<0 and -target==id: continue
		if not bridge.send_bytes(id,bytes,transfer==TRANSFER_MODE_RELIABLE):
			result = ERR_CANT_CREATE
	return result

func _lost(id:int):
	pending.erase(id)
	if active.erase(id):
		for key in latest.keys():
			if key.x==id: latest.erase(key)
		queue = queue.filter(func(item): return item[0]!=id)
		peer_disconnected.emit(id)

func _disconnect_peer(id:int,force:bool):
	if bridge: bridge.kick(id)
	if force: active.erase(id)
	_lost(id)

func _close():
	if bridge: bridge.stop_session()
	bridge = null
	password = ""
	active.clear()
	pending.clear()
	queue.clear()
	status = CONNECTION_DISCONNECTED

func _get_packet_script() -> PackedByteArray: return queue.pop_front()[3]
func _get_packet_peer() -> int: return queue[0][0] if queue else 0
func _get_packet_channel() -> int: return queue[0][1] if queue else 0
func _get_packet_mode() -> TransferMode: return queue[0][2] if queue else TRANSFER_MODE_RELIABLE
func _get_max_packet_size() -> int: return 65536-HEADER
func _get_available_packet_count() -> int: return queue.size()
func _get_connection_status() -> ConnectionStatus: return status
func _get_unique_id() -> int: return uid
func _is_server() -> bool: return server
func _is_server_relay_supported() -> bool: return false
func _set_target_peer(id:int): target = id
func _set_transfer_channel(value:int): channel = value
func _get_transfer_channel() -> int: return channel
func _set_transfer_mode(value:TransferMode): transfer = value
func _get_transfer_mode() -> TransferMode: return transfer
func _set_refuse_new_connections(value:bool): refuse = value
func _is_refusing_new_connections() -> bool: return refuse
