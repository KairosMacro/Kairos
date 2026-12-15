import json
import threading
import time
from typing import Any, Callable, Optional
import win32file
import win32pipe
import win32security

BROKER_PIPE_NAME: str = r"\\.\pipe\kairos_broker"
BUFFER_SIZE_BYTES: int = 65536
DEFAULT_TIMEOUT_MS: int = 5000
POLL_INTERVAL_SECONDS: float = 0.05


class PipeClientNode:
	def __init__(
		self,
		client_id: str,
		sec_attr: win32security.SECURITY_ATTRIBUTES,
		on_message: Callable[[str, str], None],
		on_disconnect: Optional[Callable[[str], None]] = None,
		is_host: bool = False,
	) -> None:
		self.client_id: str = client_id
		self.is_host: bool = is_host
		self.sec_attr: win32security.SECURITY_ATTRIBUTES = sec_attr
		self.on_message_callback: Callable[[str, str], None] = on_message
		self.on_disconnect_callback: Optional[Callable[[str], None]] = on_disconnect
		self.tx_name: str = f"\\\\.\\pipe\\kairos_tx_{client_id}"
		self.rx_name: str = f"\\\\.\\pipe\\kairos_rx_{client_id}"

		self.is_running: bool = True
		self.rx_handle: Optional[int] = None

		threading.Thread(target=self._run_tx_listener, daemon=True).start()
		threading.Thread(target=self._run_rx_server, daemon=True).start()

	def _run_tx_listener(self) -> None:
		while self.is_running:
			handle: int = win32pipe.CreateNamedPipe(
				self.tx_name,
				win32pipe.PIPE_ACCESS_INBOUND,
				win32pipe.PIPE_TYPE_MESSAGE
				| win32pipe.PIPE_READMODE_MESSAGE
				| win32pipe.PIPE_WAIT,
				win32pipe.PIPE_UNLIMITED_INSTANCES,
				BUFFER_SIZE_BYTES,
				BUFFER_SIZE_BYTES,
				DEFAULT_TIMEOUT_MS,
				self.sec_attr,
			)

			if handle == win32file.INVALID_HANDLE_VALUE:
				time.sleep(POLL_INTERVAL_SECONDS)
				continue

			try:
				win32pipe.ConnectNamedPipe(handle, None)
				result, data = win32file.ReadFile(handle, BUFFER_SIZE_BYTES)
				if result == 0 and data:
					payload: str = data.decode("utf-8-sig").strip()
					if payload:
						try:
							parsed = json.loads(payload)
							if (
								parsed.get("command") == "SYSTEM_DISCONNECT"
								and self.on_disconnect_callback
							):
								self.on_disconnect_callback(self.client_id)
						except json.JSONDecodeError:
							pass
						if self.on_message_callback:
							self.on_message_callback(self.client_id, payload)
			except Exception:
				pass
			finally:
				try:
					win32pipe.DisconnectNamedPipe(handle)
					win32file.CloseHandle(handle)
				except Exception:
					pass

	def _run_rx_server(self) -> None:
		while self.is_running:
			handle: int = win32pipe.CreateNamedPipe(
				self.rx_name,
				win32pipe.PIPE_ACCESS_OUTBOUND,
				win32pipe.PIPE_TYPE_MESSAGE
				| win32pipe.PIPE_READMODE_MESSAGE
				| win32pipe.PIPE_WAIT,
				win32pipe.PIPE_UNLIMITED_INSTANCES,
				BUFFER_SIZE_BYTES,
				BUFFER_SIZE_BYTES,
				DEFAULT_TIMEOUT_MS,
				self.sec_attr,
			)

			if handle == win32file.INVALID_HANDLE_VALUE:
				time.sleep(POLL_INTERVAL_SECONDS)
				continue

			self.rx_handle = handle
			try:
				win32pipe.ConnectNamedPipe(handle, None)
				while self.is_running:
					time.sleep(POLL_INTERVAL_SECONDS)
			except Exception:
				pass
			finally:
				try:
					win32pipe.DisconnectNamedPipe(handle)
					win32file.CloseHandle(handle)
				except Exception:
					pass
				self.rx_handle = None

	def write(self, data_bytes: bytes) -> bool:
		if not self.rx_handle:
			return False
		try:
			win32file.WriteFile(self.rx_handle, data_bytes)
			return True
		except Exception:
			return False

	def stop(self) -> None:
		self.is_running = False
		if self.rx_handle:
			try:
				win32file.CloseHandle(self.rx_handle)
			except Exception:
				pass


class PipeManager:
	def __init__(
		self,
		on_message_callback: Callable[[str, str], None],
		suffix: str = "",
		host_id: str = "",
	) -> None:
		self.on_message_callback: Callable[[str, str], None] = on_message_callback
		self.suffix: str = suffix
		self.host_id: str = host_id
		self.is_running: bool = False
		self.active_nodes: dict[str, PipeClientNode] = {}
		self.security_attributes: win32security.SECURITY_ATTRIBUTES = (
			self._build_null_dacl_security()
		)
		self.broker_pipe_name: str = f"{BROKER_PIPE_NAME}{suffix}"

	def _build_null_dacl_security(self) -> win32security.SECURITY_ATTRIBUTES:
		security_descriptor: win32security.SECURITY_DESCRIPTOR = (
			win32security.SECURITY_DESCRIPTOR()
		)
		security_descriptor.Initialize()
		security_descriptor.SetSecurityDescriptorDacl(True, None, False)

		security_attributes: win32security.SECURITY_ATTRIBUTES = (
			win32security.SECURITY_ATTRIBUTES()
		)
		security_attributes.bInheritHandle = True
		security_attributes.SECURITY_DESCRIPTOR = security_descriptor
		return security_attributes

	def _remove_node(self, client_id: str) -> None:
		node = self.active_nodes.pop(client_id, None)
		if node:
			print(
				f"[PIPE BROKER] Client {client_id} disconnected via SYSTEM_DISCONNECT.",
				flush=True,
			)
			node.stop()

	def start(self) -> bool:
		self.is_running = True
		threading.Thread(target=self._run_broker_loop, daemon=True).start()
		return True

	def is_node_host(self, client_id: str, host_id: Optional[str] = None) -> bool:
		h_id = host_id if host_id is not None else self.host_id
		node = self.active_nodes.get(client_id)
		if node and node.is_host:
			return True
		if h_id and (client_id == h_id or client_id.startswith(f"{h_id}_")):
			return True
		if "main" in client_id.lower() and "alt" not in client_id.lower():
			return True
		return False

	def _run_broker_loop(self) -> None:
		while self.is_running:
			handle: int = win32pipe.CreateNamedPipe(
				self.broker_pipe_name,
				win32pipe.PIPE_ACCESS_INBOUND,
				win32pipe.PIPE_TYPE_MESSAGE
				| win32pipe.PIPE_READMODE_MESSAGE
				| win32pipe.PIPE_WAIT,
				win32pipe.PIPE_UNLIMITED_INSTANCES,
				BUFFER_SIZE_BYTES,
				BUFFER_SIZE_BYTES,
				DEFAULT_TIMEOUT_MS,
				self.security_attributes,
			)

			if handle == win32file.INVALID_HANDLE_VALUE:
				time.sleep(POLL_INTERVAL_SECONDS)
				continue

			try:
				win32pipe.ConnectNamedPipe(handle, None)
				result, data = win32file.ReadFile(handle, BUFFER_SIZE_BYTES)
				if result == 0 and data:
					payload: str = data.decode("utf-8-sig").strip()
					try:
						parsed_data: dict[str, Any] = json.loads(payload)
						client_id: str = parsed_data.get("client_id", "")
						is_host: bool = bool(parsed_data.get("is_host", False))
						if client_id and client_id not in self.active_nodes:
							print(
								f"[PIPE BROKER] Provisioning dedicated channels for {client_id} (is_host={is_host})...",
								flush=True,
							)
							new_node: PipeClientNode = PipeClientNode(
								client_id,
								self.security_attributes,
								self.on_message_callback,
								self._remove_node,
								is_host=is_host,
							)
							self.active_nodes[client_id] = new_node
					except json.JSONDecodeError:
						pass
			except Exception:
				pass
			finally:
				try:
					win32pipe.DisconnectNamedPipe(handle)
					win32file.CloseHandle(handle)
				except Exception:
					pass

	def write_to_host(
		self,
		payload: str,
		host_id: Optional[str] = None,
		*,
		registered_host_only: bool = False,
	) -> bool:
		if not self.active_nodes:
			return False
		if not payload.endswith("\n"):
			payload += "\n"
		data_bytes: bytes = payload.encode("utf-8")

		delivered = False
		for client_id, node in list(self.active_nodes.items()):
			if registered_host_only and not node.is_host:
				continue
			if self.is_node_host(client_id, host_id):
				if node.write(data_bytes):
					delivered = True

		if not registered_host_only and not delivered and self.active_nodes:
			first_node = next(iter(self.active_nodes.values()))
			return first_node.write(data_bytes)
		return delivered

	def write_to_clients(
		self,
		payload: str,
		host_id: Optional[str] = None,
		exclude_id: Optional[str] = None,
	) -> bool:
		if not self.active_nodes:
			return False
		if not payload.endswith("\n"):
			payload += "\n"
		data_bytes: bytes = payload.encode("utf-8")

		delivered = False
		for client_id, node in list(self.active_nodes.items()):
			if exclude_id and client_id == exclude_id:
				continue
			if not self.is_node_host(client_id, host_id):
				if node.write(data_bytes):
					delivered = True
		return delivered

	def write(self, payload: str, exclude_id: Optional[str] = None) -> bool:
		if not self.active_nodes:
			return False

		if not payload.endswith("\n"):
			payload += "\n"
		data_bytes: bytes = payload.encode("utf-8")
		dead_clients: list[str] = []

		nodes = list(self.active_nodes.items())
		for client_id, node in nodes:
			if exclude_id and client_id == exclude_id:
				continue
			success: bool = node.write(data_bytes)
			if not success and not node.rx_handle:
				dead_clients.append(client_id)

		for client_id in dead_clients:
			if client_id in self.active_nodes:
				del self.active_nodes[client_id]

		return True

	def stop(self) -> None:
		self.is_running = False
		for node in self.active_nodes.values():
			node.stop()
		self.active_nodes.clear()
