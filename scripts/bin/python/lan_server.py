import asyncio
import json
import threading
from typing import Any, Callable, Optional
import websockets
from websockets.server import WebSocketServerProtocol

DEFAULT_PORT: int = 8765


class LanServerNode:
	def __init__(
		self,
		port: int = DEFAULT_PORT,
		on_message_callback: Optional[Callable[[str, str], None]] = None,
	) -> None:
		self.port: int = port
		self.on_message_callback: Optional[Callable[[str, str], None]] = (
			on_message_callback
		)
		self.is_running: bool = False
		self.clients: set[WebSocketServerProtocol] = set()
		self.event_loop: Optional[asyncio.AbstractEventLoop] = None

	def start(self) -> bool:
		self.is_running = True
		threading.Thread(target=self._run_server_thread, daemon=True).start()
		return True

	def _run_server_thread(self) -> None:
		self.event_loop = asyncio.new_event_loop()
		asyncio.set_event_loop(self.event_loop)
		self.event_loop.run_until_complete(self._main())

	async def _main(self) -> None:
		async with websockets.serve(self._handle_client, "0.0.0.0", self.port):
			while self.is_running:
				await asyncio.sleep(0.5)

	async def _handle_client(self, websocket: WebSocketServerProtocol) -> None:
		self.clients.add(websocket)
		try:
			async for raw_message in websocket:
				if self.on_message_callback:
					self.on_message_callback(str(websocket.remote_address), str(raw_message))
		except Exception:
			pass
		finally:
			self.clients.remove(websocket)

	def broadcast(self, payload: str) -> None:
		if not self.event_loop or not self.clients:
			return
		asyncio.run_coroutine_threadsafe(self._broadcast_async(payload), self.event_loop)

	async def _broadcast_async(self, payload: str) -> None:
		tasks = [asyncio.create_task(client.send(payload)) for client in self.clients]
		if tasks:
			await asyncio.wait(tasks)

	def stop(self) -> None:
		self.is_running = False
		if self.event_loop:
			self.event_loop.call_soon_threadsafe(self.event_loop.stop)
