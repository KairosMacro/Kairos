import json
import time
import base64
import os
import uuid
import threading
import paho.mqtt.client as mqtt
from cryptography.fernet import Fernet
from cryptography.hazmat.primitives.asymmetric import rsa, padding
from cryptography.hazmat.primitives import hashes, serialization
from typing import Any, Callable, Optional

DEFAULT_PORT: int = 1883
QOS_LEVEL: int = 1


class MqttClientNode:
	def __init__(
		self,
		master_token: str,
		client_id: str | None = None,
		broker_address_override: str = "",
		channel_id_override: str = "",
		on_message_callback: Callable[[str, str], None] | None = None,
		debug_mode: bool = False,
	) -> None:
		raw_b64: str = master_token.replace("KairosConnect://", "")
		try:
			decoded: str = base64.b64decode(raw_b64).decode("utf-8")
			if decoded.startswith("{"):
				payload: dict[str, str] = json.loads(decoded)
				self.server_public_key_pem: str = payload.get("k", "").strip()
				self.auth_secret: str = payload.get("auth", "").strip()
			else:
				self.server_public_key_pem: str = decoded.strip()
				self.auth_secret: str = ""
		except Exception as e:
			print(f"[ERROR] Failed to parse KairosConnect token: {e}")
			self.server_public_key_pem = ""
			self.auth_secret = ""

		self.broker_address = broker_address_override
		self.channel_id = channel_id_override

		self.client_id: str = client_id or f"node_{uuid.uuid4().hex[:8]}"
		self.on_message_callback: Callable[[str, str], None] | None = on_message_callback
		self.debug_mode: bool = debug_mode

		self.is_connected: bool = False
		self.has_time_sync: bool = False
		self.time_offset: float = 0.0
		self.current_nonce: str = ""
		self.last_handshake_time: float = 0.0

		self.aes_key: bytes = Fernet.generate_key()
		self.cipher: Fernet = Fernet(self.aes_key)
		self.server_public_key: Optional[rsa.RSAPublicKey] = self.load_public_key()

		self.client: mqtt.Client = mqtt.Client(
			mqtt.CallbackAPIVersion.VERSION2, client_id=self.client_id
		)
		self.client.on_connect = self.handle_connect
		self.client.on_message = self.handle_message

		self.handshake_topic: str = f"{self.channel_id}/handshake"
		self.tx_chat_topic: str = (
			f"{self.channel_id}/chat/client_to_server/{self.client_id}"
		)
		self.rx_chat_topic: str = (
			f"{self.channel_id}/chat/server_to_client/{self.client_id}"
		)
		self.lwt_topic: str = f"{self.channel_id}/lwt/{self.client_id}"
		self.server_status_topic: str = f"{self.channel_id}/server_status"

	def load_public_key(self) -> Optional[rsa.RSAPublicKey]:
		if not self.server_public_key_pem:
			return None
		try:
			return serialization.load_pem_public_key(
				self.server_public_key_pem.encode("utf-8")
			)
		except Exception as error:
			if self.debug_mode:
				print(f"[ERROR] Invalid public key format: {error}")
			return None

	def start(self) -> bool:
		if not self.server_public_key:
			return False

		self.client.will_set(self.lwt_topic, payload="offline", qos=QOS_LEVEL)
		try:
			self.client.connect_async(self.broker_address, DEFAULT_PORT)
			self.client.loop_start()
			threading.Thread(target=self._heartbeat_loop, daemon=True).start()
			return True
		except Exception:
			return False

	def _heartbeat_loop(self) -> None:
		while True:
			time.sleep(15.0)
			if not self.is_connected or not self.has_time_sync:
				continue
			try:
				payload: dict[str, Any] = {
					"sender": self.client_id,
					"command": "PING",
					"timestamp": time.time() + self.time_offset,
				}
				json_payload: str = json.dumps(payload)
				encrypted_payload: bytes = self.cipher.encrypt(json_payload.encode("utf-8"))
				self.client.publish(self.tx_chat_topic, encrypted_payload, qos=0)
			except Exception:
				pass

	def stop(self) -> None:
		self.client.loop_stop()
		self.client.disconnect()
		self.is_connected = False
		self.has_time_sync = False

	def handle_connect(
		self,
		client: mqtt.Client,
		userdata: Any,
		flags: Any,
		reason_code: Any,
		properties: Any,
	) -> None:
		if reason_code == 0:
			self.is_connected = True
			response_topic: str = f"{self.channel_id}/handshake_response/{self.client_id}"
			self.client.on_subscribe = self.handle_subscribe
			self.client.subscribe(
				[
					(response_topic, QOS_LEVEL),
					(self.rx_chat_topic, QOS_LEVEL),
					(self.server_status_topic, QOS_LEVEL),
				]
			)
			return

	def handle_subscribe(
		self,
		client: mqtt.Client,
		userdata: Any,
		mid: Any,
		reason_codes: Any,
		properties: Any = None,
	) -> None:
		self.send_handshake()

	def send_handshake(self) -> None:
		if not self.server_public_key:
			return
		now: float = time.time()
		if not self.has_time_sync and (now - self.last_handshake_time) < 2.0:
			return

		self.last_handshake_time = now
		self.current_nonce = uuid.uuid4().hex
		handshake_inner: dict[str, Any] = {
			"aes_key": base64.b64encode(self.aes_key).decode("utf-8"),
			"auth": self.auth_secret,
		}
		encrypted_aes_key: bytes = self.server_public_key.encrypt(
			json.dumps(handshake_inner).encode("utf-8"),
			padding.OAEP(
				mgf=padding.MGF1(algorithm=hashes.SHA256()),
				algorithm=hashes.SHA256(),
				label=None,
			),
		)

		payload: dict[str, Any] = {
			"client_id": self.client_id,
			"encrypted_aes_key": base64.b64encode(encrypted_aes_key).decode("utf-8"),
			"nonce": self.current_nonce,
		}
		self.client.publish(self.handshake_topic, json.dumps(payload), qos=QOS_LEVEL)

	def handle_message(self, client: mqtt.Client, userdata: Any, message: Any) -> None:
		if "server_status" in message.topic:
			status: str = message.payload.decode("utf-8")
			if status == "offline":
				self.has_time_sync = False
				self.last_handshake_time = 0.0
				if self.on_message_callback:
					self.on_message_callback(
						"System",
						'{"command": "INFO", "data": {"text": "Host server disconnected. Secure channel closed."}}',
					)
			elif status == "online":
				self.send_handshake()
			return

		if "handshake_response" in message.topic:
			self.process_time_sync(message.payload)
			return

		if "server_to_client" in message.topic:
			self.process_chat(message.payload)
			return

	def process_time_sync(self, encrypted_payload: bytes) -> None:
		if self.has_time_sync:
			return

		try:
			decrypted_string: str = self.cipher.decrypt(encrypted_payload).decode("utf-8")
			payload_data: dict[str, Any] = json.loads(decrypted_string)

			if payload_data.get("echo_nonce") != self.current_nonce:
				return

			server_time: float = payload_data.get("server_time", 0.0)
			self.time_offset = server_time - time.time()
			self.has_time_sync = True
			print(
				f"[STATUS] WAN connected and handshaked with Host on {self.broker_address}",
				flush=True,
			)
		except Exception:
			return

	def process_chat(self, encrypted_payload: bytes) -> None:
		try:
			decrypted_string: str = self.cipher.decrypt(encrypted_payload).decode("utf-8")
			payload_data: dict[str, Any] = json.loads(decrypted_string)
			sender: str = payload_data.get("sender", "Unknown")
			text: str = payload_data.get("text", "")
			if self.on_message_callback:
				self.on_message_callback(sender, text)
		except Exception:
			return

	def send_message(self, text: str) -> bool:
		if not self.has_time_sync:
			return False

		payload: dict[str, Any] = {
			"sender": self.client_id,
			"text": text,
			"timestamp": time.time() + self.time_offset,
		}
		try:
			json_payload: str = json.dumps(payload)
			encrypted_payload: bytes = self.cipher.encrypt(json_payload.encode("utf-8"))
			self.client.publish(self.tx_chat_topic, encrypted_payload, qos=QOS_LEVEL)
			return True
		except Exception:
			return False
