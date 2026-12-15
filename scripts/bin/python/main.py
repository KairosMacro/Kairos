import importlib
import json
import os
import queue
import sys
import threading
import time
import traceback
from typing import Any, Optional

SCRIPT_DIR: str = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
	sys.path.insert(0, SCRIPT_DIR)


REQUIRED_PACKAGES: list[str] = [
	"win32file",
	"win32pipe",
	"win32security",
	"websockets",
	"paho.mqtt",
	"cryptography",
]


def verify_dependencies() -> bool:
	has_missing: bool = False
	for package_name in REQUIRED_PACKAGES:
		try:
			importlib.import_module(package_name)
		except ImportError:
			print(f"[CRITICAL] Missing package: {package_name}", flush=True)
			has_missing = True
	if has_missing:
		print("Run: pip install pywin32 websockets paho-mqtt cryptography", flush=True)
		return False
	return True


if not verify_dependencies():
	input("\nPress Enter to exit...")
	sys.exit(1)

from lan_client import LanClientNode
from lan_server import LanServerNode
from pipe_manager import PipeManager
from wan_client import MqttClientNode
from wan_server import MqttServerNode

SERVER_PRIV_KEY: str = os.path.join(SCRIPT_DIR, "server_private.pem")
SERVER_PUB_KEY: str = os.path.join(SCRIPT_DIR, "server_public.pem")
CONFIG_FILE: str = os.path.join(SCRIPT_DIR, "server_config.json")
QUEUE_TIMEOUT_SECONDS: float = 0.1
DEFAULT_LAN_PORT: int = 8765


class DualLogger:
	def __init__(self, filepath: str, redact_tokens: Optional[list[str]] = None) -> None:
		self.terminal = sys.stdout
		self.filepath = filepath
		self.redact_tokens: list[str] = redact_tokens or []
		try:
			os.makedirs(os.path.dirname(os.path.abspath(filepath)), exist_ok=True)
			self.log = open(filepath, "w", encoding="utf-8")
		except Exception:
			self.log = None

	def write(self, message: str) -> None:
		sanitized: str = message
		for tok in self.redact_tokens:
			if tok:
				sanitized = sanitized.replace(tok, "[CHANNEL_REDACTED]")
		try:
			self.terminal.write(sanitized)
		except Exception:
			pass
		if self.log:
			try:
				self.log.write(sanitized)
				self.log.flush()
			except Exception:
				pass

	def flush(self) -> None:
		try:
			self.terminal.flush()
		except Exception:
			pass
		if self.log:
			try:
				self.log.flush()
			except Exception:
				pass

	def isatty(self) -> bool:
		return getattr(self.terminal, "isatty", lambda: False)()


log_file_path: str = os.path.join(
	SCRIPT_DIR, "..", "..", "..", "logs", "comms", "python_out.log"
)
redact_list: list[str] = []
for i, arg in enumerate(sys.argv):
	if arg == "--log" and i + 1 < len(sys.argv):
		log_file_path = sys.argv[i + 1]
	elif arg in ("--topic", "--token") and i + 1 < len(sys.argv):
		val = sys.argv[i + 1].strip()
		if val and len(val) >= 4:
			redact_list.append(val)

try:
	sys.stdout = DualLogger(log_file_path, redact_tokens=redact_list)
	sys.stderr = sys.stdout
except Exception:
	pass


class CommsRouter:
	def __init__(
		self,
		is_host: bool = False,
		channel_id: str = "secure_net_01",
		broker_address: str = "auto",
		enable_wan: bool = True,
		enable_lan: bool = True,
		enable_ipc: bool = True,
		pipe_suffix: str = "",
		client_id: str = "",
	) -> None:
		self.is_host: bool = is_host
		self.channel_id: str = channel_id
		self.broker_address: str = broker_address
		self.enable_wan: bool = enable_wan
		self.enable_lan: bool = enable_lan
		self.enable_ipc: bool = enable_ipc
		self.pipe_suffix: str = pipe_suffix
		self.client_id: str = client_id
		self.is_running: bool = False

		self.rx_queue: queue.Queue[dict[str, Any]] = queue.Queue()

		self.pipe_subsystem: Optional[PipeManager] = None
		self.wan_server: Optional[MqttServerNode] = None
		self.wan_client: Optional[MqttClientNode] = None
		self.lan_server: Optional[LanServerNode] = None
		self.lan_client: Optional[LanClientNode] = None

	def start(
		self,
		wan_conn_string: str = "",
		wan_server_pub_pem: str = "",
		lan_host_ip: str = "",
		lan_port: int = DEFAULT_LAN_PORT,
	) -> None:
		self.is_running = True
		print("[ROUTER] Booting pipe subsystem...", flush=True)

		self.pipe_subsystem = PipeManager(
			on_message_callback=self.handle_pipe_message,
			suffix=self.pipe_suffix,
			host_id=self.client_id,
		)
		self.pipe_subsystem.start()
		print("[ROUTER] Pipes active (kairos_tx / kairos_rx).", flush=True)

		if self.is_host:
			self._start_host_services(lan_port)
		else:
			self._start_client_services(
				wan_conn_string, wan_server_pub_pem, lan_host_ip, lan_port
			)

		threading.Thread(target=self._process_dispatch_loop, daemon=True).start()
		print("[ROUTER] Dispatch loop running.", flush=True)

	def _start_host_services(self, lan_port: int) -> None:
		if self.enable_wan:
			print(
				f"[ROUTER] Starting WAN host node on broker: {self.broker_address}, channel: (Hidden)",
				flush=True,
			)
			self.wan_server = MqttServerNode(
				channel_id=self.channel_id,
				private_key_path=SERVER_PRIV_KEY,
				public_key_path=SERVER_PUB_KEY,
				broker_address=self.broker_address,
				on_message_callback=self.handle_network_message,
				debug_mode=False,
			)
			server_started: bool = self.wan_server.start()
			if server_started:
				token: str = self.wan_server.get_master_token()
				print("[ROUTER] GENERATED_TOKEN: (Hidden)", flush=True)
				if self.pipe_subsystem:

					def deliver_host_invite() -> None:
						token_payload = {
							"source": "system",
							"type": "master_token",
							"router_pid": os.getpid(),
							"token": token,
							"topic": self.channel_id,
							"port": self.wan_server.broker_port,
							"resolved_broker": self.wan_server.broker_address,
						}
						while self.is_running:
							if self.pipe_subsystem.write_to_host(
								json.dumps(token_payload),
								host_id=self.client_id,
								registered_host_only=True,
							):
								return
							time.sleep(0.5)

					threading.Thread(target=deliver_host_invite, daemon=True).start()
			else:
				print("[WARN] WAN server failed to connect to public broker.", flush=True)

		if self.enable_lan:
			print(f"[ROUTER] Starting LAN server on port: {lan_port}", flush=True)
			self.lan_server = LanServerNode(
				port=lan_port, on_message_callback=self.handle_network_message
			)
			self.lan_server.start()

		threading.Thread(target=self._status_loop, daemon=True).start()

	def _status_loop(self) -> None:
		import time

		while self.is_running:
			time.sleep(1.0)
			if not self.pipe_subsystem:
				continue

			lan_count = 0
			wan_count = 0
			pipe_count = max(0, len(self.pipe_subsystem.active_nodes) - 1)

			if self.lan_server and hasattr(self.lan_server, "clients"):
				lan_count = len(self.lan_server.clients)
			if self.wan_server and hasattr(self.wan_server, "client_ciphers"):
				if hasattr(self.wan_server, "prune_stale_clients"):
					self.wan_server.prune_stale_clients()
				wan_count = len(self.wan_server.client_ciphers)

			status_msg = {
				"command": "SYSTEM_STATUS",
				"is_host": True,
				"lan_count": lan_count,
				"wan_count": wan_count,
				"pipe_count": pipe_count,
			}
			self.pipe_subsystem.write(json.dumps(status_msg))

	def _start_client_services(
		self,
		wan_conn_string: str,
		wan_server_pub_pem: str,
		lan_host_ip: str,
		lan_port: int,
	) -> None:
		if self.enable_wan and wan_conn_string.startswith("KairosConnect://"):
			print("[ROUTER] Starting WAN client node...", flush=True)
			self.wan_client = MqttClientNode(
				master_token=wan_conn_string,
				client_id=self.client_id or None,
				broker_address_override=self.broker_address,
				channel_id_override=self.channel_id,
				on_message_callback=self.handle_network_message,
				debug_mode=True,
			)
			self.wan_client.start()

		if self.enable_lan and lan_host_ip:
			print(
				f"[ROUTER] Starting LAN client node to {lan_host_ip}:{lan_port}...",
				flush=True,
			)
			self.lan_client = LanClientNode(
				server_ip=lan_host_ip,
				port=lan_port,
				on_message_callback=self.handle_network_message,
			)
			self.lan_client.start()

		threading.Thread(target=self._client_status_loop, daemon=True).start()

	def _client_status_loop(self) -> None:
		import time

		while self.is_running:
			time.sleep(1.0)
			if not self.pipe_subsystem:
				continue

			lan_state = "Disconnected"
			wan_state = "Disconnected"

			if self.lan_client and hasattr(self.lan_client, "connection"):
				lan_state = (
					"Connected" if self.lan_client.connection is not None else "Disconnected"
				)
			if self.wan_client and hasattr(self.wan_client, "is_connected"):
				wan_state = (
					"Connected"
					if (
						self.wan_client.is_connected
						and getattr(self.wan_client, "has_time_sync", False)
					)
					else (
						"Connecting..." if self.wan_client.is_connected else "Disconnected"
					)
				)

			status_msg = {
				"command": "SYSTEM_STATUS",
				"is_host": False,
				"lan_state": lan_state,
				"wan_state": wan_state,
				"pipe_count": len(self.pipe_subsystem.active_nodes),
			}
			self.pipe_subsystem.write(json.dumps(status_msg))

	def handle_pipe_message(self, client_id: str, raw_payload: str) -> None:
		try:
			parsed_data: dict[str, Any] = json.loads(raw_payload)
			parsed_data["source"] = "pipe"
			parsed_data["_pipe_client_id"] = client_id
			self.rx_queue.put(parsed_data)
		except json.JSONDecodeError as err:
			print(f"[ERROR] Pipe JSON parse failed: {err}", flush=True)

	def handle_network_message(self, sender_id: str, raw_payload: str) -> None:
		try:
			parsed_data: dict[str, Any] = json.loads(raw_payload)
			parsed_data["source"] = "network"
			self.rx_queue.put(parsed_data)
		except json.JSONDecodeError as err:
			print(f"[ERROR] Network JSON parse failed: {err}", flush=True)

	def _process_dispatch_loop(self) -> None:
		while self.is_running:
			try:
				packet: dict[str, Any] = self.rx_queue.get(timeout=QUEUE_TIMEOUT_SECONDS)
			except queue.Empty:
				continue

			source: str = packet.get("source", "")
			pipe_client_id: str = packet.get("_pipe_client_id", "")
			clean_packet: dict[str, Any] = {
				k: v for k, v in packet.items() if not k.startswith("_")
			}
			serialized_packet: str = json.dumps(clean_packet)

			if source == "pipe":
				if packet.get("command") == "SHUTDOWN":
					sender = str(packet.get("sender_id", "")).lower()
					if not self.is_host:
						print(
							f"[ROUTER] Shutdown signal received via IPC from {sender}. Terminating client router...",
							flush=True,
						)
						self.is_running = False
						os._exit(0)
					else:
						print(
							f"[ROUTER] Host router ignores IPC SHUTDOWN packet from {sender}.",
							flush=True,
						)
						continue

				if not self.is_host:
					self._broadcast_to_networks(serialized_packet)
				else:
					is_from_host: bool = (
						self.pipe_subsystem.is_node_host(pipe_client_id, self.client_id)
						if self.pipe_subsystem
						else True
					)
					if is_from_host:
						self._broadcast_to_networks(serialized_packet)
						if self.pipe_subsystem and self.enable_ipc:
							self.pipe_subsystem.write_to_clients(
								serialized_packet, host_id=self.client_id
							)
					else:
						if self.pipe_subsystem:
							self.pipe_subsystem.write_to_host(
								serialized_packet, host_id=self.client_id
							)
				continue

			if source == "network" and self.pipe_subsystem:
				if not self.is_host:
					self.pipe_subsystem.write(serialized_packet)
				else:
					self.pipe_subsystem.write_to_host(
						serialized_packet, host_id=self.client_id
					)

	def _broadcast_to_networks(self, serialized_packet: str) -> None:
		if self.is_host:
			if self.wan_server:
				self.wan_server.broadcast(serialized_packet)
			if self.lan_server:
				self.lan_server.broadcast(serialized_packet)
			return

		if self.wan_client:
			self.wan_client.send_message(serialized_packet)
		if self.lan_client:
			self.lan_client.send_message(serialized_packet)

	def stop(self) -> None:
		self.is_running = False
		if self.pipe_subsystem:
			self.pipe_subsystem.stop()
		if self.wan_server:
			self.wan_server.stop()
		if self.wan_client:
			self.wan_client.stop()
		if self.lan_server:
			self.lan_server.stop()
		if self.lan_client:
			self.lan_client.stop()


if __name__ == "__main__":
	import argparse

	parser = argparse.ArgumentParser(description="Kairos Comms Router")
	parser.add_argument("--host", type=int, default=1)
	parser.add_argument("--lan", type=int, default=1)
	parser.add_argument("--wan", type=int, default=1)
	parser.add_argument("--ipc", type=int, default=1)
	parser.add_argument("--port", type=int, default=8765)
	parser.add_argument("--ip", type=str, default="127.0.0.1")
	parser.add_argument("--token", type=str, default="")
	parser.add_argument("--suffix", type=str, default="")
	parser.add_argument("--broker", type=str, default="auto")
	parser.add_argument("--topic", type=str, default="secure_net_01")
	parser.add_argument("--parent", type=int, default=0)
	parser.add_argument("--client-id", type=str, default="")
	parser.add_argument("--log", type=str, default="")
	args = parser.parse_args()

	if args.parent > 0:

		def watch_parent() -> None:
			import ctypes

			kernel32 = ctypes.windll.kernel32
			handle = kernel32.OpenProcess(0x00100000, False, args.parent)  # SYNCHRONIZE
			if handle:
				kernel32.WaitForSingleObject(handle, 0xFFFFFFFF)  # INFINITE
				kernel32.CloseHandle(handle)
				print("\n[STATUS] Parent process terminated. Auto-exiting.", flush=True)
				import os

				os._exit(0)

		threading.Thread(target=watch_parent, daemon=True).start()

	is_host: bool = bool(args.host)
	enable_wan: bool = bool(args.wan)
	enable_lan: bool = bool(args.lan)
	enable_ipc: bool = bool(args.ipc)

	def handle_exit() -> None:
		print("\n[STATUS] Terminating router...", flush=True)
		print("[STATUS] Process annihilated. Sockets and pipes released.", flush=True)
		os._exit(0)

	try:
		router: CommsRouter = CommsRouter(
			is_host=is_host,
			channel_id=args.topic,
			broker_address=args.broker,
			enable_wan=enable_wan,
			enable_lan=enable_lan,
			enable_ipc=enable_ipc,
			pipe_suffix=args.suffix,
			client_id=args.client_id,
		)

		router.start(wan_conn_string=args.token, lan_host_ip=args.ip, lan_port=args.port)

		print(
			"[STATUS] Router initialized. Running indefinitely. Press Ctrl+C to terminate.",
			flush=True,
		)

		shutdown_event: threading.Event = threading.Event()
		while not shutdown_event.is_set():
			shutdown_event.wait(timeout=1.0)

	except KeyboardInterrupt:
		handle_exit()
	except Exception as unhandled_err:
		print("\n[FATAL ERROR CRASH]", flush=True)
		traceback.print_exc()
		os._exit(1)
