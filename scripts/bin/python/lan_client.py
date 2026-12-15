import asyncio
import threading
from typing import Callable, Optional
import websockets


class LanClientNode:
	def __init__(
		self,
		server_ip: str,
		port: int = 8765,
		on_message_callback: Optional[Callable[[str, str], None]] = None,
	) -> None:
		self.uri: str = f"ws://{server_ip}:{port}"
		self.on_message_callback: Optional[Callable[[str, str], None]] = (
			on_message_callback
		)
		self.is_running: bool = False
		self.event_loop: Optional[asyncio.AbstractEventLoop] = None
		self.connection: Optional[websockets.WebSocketClientProtocol] = None

	def start(self) -> bool:
		self.is_running = True
		threading.Thread(target=self._run_client_thread, daemon=True).start()
		return True

	def _run_client_thread(self) -> None:
		self.event_loop = asyncio.new_event_loop()
		asyncio.set_event_loop(self.event_loop)
		self.event_loop.run_until_complete(self._main())

	async def _main(self) -> None:
		while self.is_running:
			try:
				async with websockets.connect(self.uri) as websocket:
					self.connection = websocket
					print(f"[STATUS] Connected to LAN server at {self.uri}", flush=True)
					async for raw_message in websocket:
						if self.on_message_callback:
							self.on_message_callback("lan_host", str(raw_message))
			except Exception as e:
				print(f"[ERROR] LAN connect to {self.uri} failed: {e}", flush=True)
			finally:
				if self.connection:
					if self.on_message_callback:
						self.on_message_callback(
							"System",
							'{"command": "INFO", "data": {"text": "Host server disconnected. Secure channel closed."}}',
						)
				self.connection = None
			if self.is_running:
				await asyncio.sleep(2.0)

	def send_message(self, payload: str) -> bool:
		if not self.connection or not self.event_loop:
			return False
		asyncio.run_coroutine_threadsafe(self.connection.send(payload), self.event_loop)
		return True

	def stop(self) -> None:
		self.is_running = False
		if self.event_loop:
			self.event_loop.call_soon_threadsafe(self.event_loop.stop)
