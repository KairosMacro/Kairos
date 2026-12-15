import json
import time
import os
import base64
import concurrent.futures
import paho.mqtt.client as mqtt
from cryptography.fernet import Fernet
from cryptography.hazmat.primitives.asymmetric import rsa, padding
from cryptography.hazmat.primitives import hashes, serialization
from typing import Any, Callable

BROKER_ADDRESSES: list[str] = ["broker.emqx.io", "broker.hivemq.com"]
DEFAULT_PORT: int = 1883
CONNECTION_TIMEOUT: float = 3.0
MAX_WORKERS: int = 4
QOS_LEVEL: int = 1
MAX_TIME_DIFF_SECONDS: float = 5.0


class BrokerTester:
	def __init__(self, broker_url: str, port: int) -> None:
		self.broker_url: str = broker_url
		self.port: int = port

	def test_connection(self) -> tuple[str, float]:
		latencies: list[float] = []
		print(f"[WAN TEST] Pinging {self.broker_url} (8x)...", flush=True)
		import socket

		for _ in range(2):
			start_time: float = time.time()
			try:
				sock = socket.create_connection((self.broker_url, self.port), timeout=0.8)
				sock.close()
				latencies.append(time.time() - start_time)
			except Exception:
				pass
			time.sleep(0.02)

		if not latencies:
			print(f"[WAN TEST] {self.broker_url} completely failed.", flush=True)
			return (self.broker_url, float("inf"))

		avg_latency = sum(latencies) / len(latencies)
		print(
			f"[WAN TEST] {self.broker_url} average: {avg_latency * 1000:.1f} ms",
			flush=True,
		)
		return (self.broker_url, avg_latency)


class MqttServerNode:
	def __init__(
		self,
		channel_id: str,
		private_key_path: str,
		public_key_path: str,
		broker_address: str = "auto",
		broker_port: int = DEFAULT_PORT,
		on_message_callback: Callable[[str, str], None] | None = None,
		debug_mode: bool = False,
	) -> None:
		self.channel_id: str = channel_id
		self.private_key_path: str = private_key_path
		self.public_key_path: str = public_key_path
		self.broker_address: str = broker_address
		self.broker_port: int = broker_port
		self.on_message_callback: Callable[[str, str], None] | None = on_message_callback
		self.debug_mode: bool = debug_mode

		self.is_connected: bool = False
		self.client_ciphers: dict[str, Fernet] = {}
		self.client_last_seen: dict[str, float] = {}
		self.auth_secret: str = ""
		self.private_key: rsa.RSAPrivateKey = self.load_or_generate_keys()
		self.client: mqtt.Client = mqtt.Client(
			mqtt.CallbackAPIVersion.VERSION2, client_id=f"srv_{channel_id[:8]}"
		)
		self.client.on_connect = self.handle_connect
		self.client.on_message = self.handle_message

		self.handshake_topic: str = f"{self.channel_id}/handshake"
		self.rx_chat_filter: str = f"{self.channel_id}/chat/client_to_server/+"
		self.tx_chat_prefix: str = f"{self.channel_id}/chat/server_to_client/"
		self.lwt_topic_filter: str = f"{self.channel_id}/lwt/+"
		self.server_status_topic: str = f"{self.channel_id}/server_status"
		self.client.will_set(
			self.server_status_topic, payload="offline", qos=QOS_LEVEL, retain=True
		)

	def load_or_generate_keys(self) -> rsa.RSAPrivateKey:
		auth_path: str = os.path.join(
			os.path.dirname(self.private_key_path), "server_auth.pem"
		)
		legacy_auth_path: str = os.path.join(
			os.path.dirname(self.private_key_path), "server_auth.txt"
		)
		if not os.path.exists(auth_path) and os.path.exists(legacy_auth_path):
			try:
				os.replace(legacy_auth_path, auth_path)
			except Exception:
				pass
		if os.path.exists(auth_path):
			try:
				with open(auth_path, "r", encoding="utf-8") as af:
					self.auth_secret = af.read().strip()
			except Exception:
				self.auth_secret = ""
		if not self.auth_secret:
			import secrets

			self.auth_secret = secrets.token_hex(16)
			try:
				with open(auth_path, "w", encoding="utf-8") as af:
					af.write(self.auth_secret)
			except Exception:
				pass

		if os.path.exists(self.private_key_path) and os.path.exists(self.public_key_path):
			try:
				with open(self.private_key_path, "rb") as key_file:
					return serialization.load_pem_private_key(key_file.read(), password=None)
			except Exception as error:
				if self.debug_mode:
					print(f"[DEBUG] Error loading keys: {error}")

		private_key: rsa.RSAPrivateKey = rsa.generate_private_key(
			public_exponent=65537, key_size=2048
		)
		public_key: rsa.RSAPublicKey = private_key.public_key()

		with open(self.private_key_path, "wb") as key_file:
			key_file.write(
				private_key.private_bytes(
					encoding=serialization.Encoding.PEM,
					format=serialization.PrivateFormat.TraditionalOpenSSL,
					encryption_algorithm=serialization.NoEncryption(),
				)
			)

		with open(self.public_key_path, "wb") as key_file:
			key_file.write(
				public_key.public_bytes(
					encoding=serialization.Encoding.PEM,
					format=serialization.PublicFormat.SubjectPublicKeyInfo,
				)
			)

		return private_key

	def resolve_broker(self) -> str:
		if self.broker_address.lower() not in ["auto", "automatic"]:
			return self.broker_address

		best_broker: str = "broker.emqx.io"
		lowest_latency: float = float("inf")
		try:
			with concurrent.futures.ThreadPoolExecutor(
				max_workers=MAX_WORKERS
			) as executor:
				testers: list[BrokerTester] = [
					BrokerTester(b, self.broker_port) for b in BROKER_ADDRESSES
				]
				results = [executor.submit(tester.test_connection) for tester in testers]
				for future in concurrent.futures.as_completed(results):
					broker, latency = future.result()
					if latency < lowest_latency:
						lowest_latency = latency
						best_broker = broker
		except Exception:
			pass
		return best_broker or "broker.emqx.io"

	def start(self) -> bool:
		selected_broker: str = self.resolve_broker()
		if not selected_broker:
			return False

		self.broker_address = selected_broker
		try:
			self.client.connect(self.broker_address, self.broker_port)
			self.client.loop_start()
			return True
		except Exception as error:
			if self.debug_mode:
				print(f"[DEBUG] Server connect failed: {error}")
			return False

	def stop(self) -> None:
		self.client.loop_stop()
		self.client.disconnect()
		self.is_connected = False

	def get_connection_string(self) -> str:
		return f"{self.broker_address}|{self.channel_id}"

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
			self.client.subscribe(self.handshake_topic, qos=QOS_LEVEL)
			self.client.subscribe(self.rx_chat_filter, qos=QOS_LEVEL)
			self.client.subscribe(self.lwt_topic_filter, qos=QOS_LEVEL)
			self.client.publish(
				self.server_status_topic, payload="online", qos=QOS_LEVEL, retain=True
			)

	def handle_message(self, client: mqtt.Client, userdata: Any, message: Any) -> None:
		if message.topic == self.handshake_topic:
			self.process_handshake(message.payload)
			return

		if "/chat/client_to_server/" in message.topic:
			self.process_chat(message.topic, message.payload)
			return

		if "/lwt/" in message.topic:
			self.process_lwt(message.topic)
			return

	def process_handshake(self, payload_bytes: bytes) -> None:
		try:
			payload_data: dict[str, Any] = json.loads(payload_bytes.decode("utf-8"))
			target_client: str = payload_data["client_id"]
			client_nonce: str = payload_data.get("nonce", "")

			encrypted_key_bytes: bytes = base64.b64decode(
				payload_data.get(
					"encrypted_envelope", payload_data.get("encrypted_aes_key", "")
				)
			)

			decrypted_bytes: bytes = self.private_key.decrypt(
				encrypted_key_bytes,
				padding.OAEP(
					mgf=padding.MGF1(algorithm=hashes.SHA256()),
					algorithm=hashes.SHA256(),
					label=None,
				),
			)

			decrypted_str: str = decrypted_bytes.decode("utf-8", errors="ignore")
			if decrypted_str.startswith("{"):
				inner_data: dict[str, Any] = json.loads(decrypted_str)
				client_auth: str = inner_data.get("auth", "")
				raw_aes_key: bytes = base64.b64decode(inner_data["aes_key"])
			else:
				client_auth = ""
				raw_aes_key = decrypted_bytes

			if self.auth_secret and client_auth != self.auth_secret:
				if self.debug_mode:
					print(
						f"[SECURITY] Handshake dropped: Invalid auth secret from {target_client}."
					)
				return

			if not self.auth_secret and target_client in self.client_ciphers:
				last_active: float = self.client_last_seen.get(target_client, 0.0)
				if (time.time() - last_active) < 30.0:
					if self.debug_mode:
						print(
							f"[SECURITY] Handshake rejected: {target_client} is already actively connected."
						)
					return

			cipher: Fernet = Fernet(raw_aes_key)
			self.client_ciphers[target_client] = cipher
			self.client_last_seen[target_client] = time.time()

			response_topic: str = f"{self.channel_id}/handshake_response/{target_client}"
			response_payload: dict[str, Any] = {
				"server_time": time.time(),
				"echo_nonce": client_nonce,
			}
			encrypted_resp: bytes = cipher.encrypt(
				json.dumps(response_payload).encode("utf-8")
			)
			self.client.publish(response_topic, encrypted_resp, qos=QOS_LEVEL)
			if self.debug_mode:
				print(f"[DEBUG] Handshake processed and reply sent to {target_client}")
		except Exception as error:
			if self.debug_mode:
				print(f"[ERROR] Failed to process handshake: {error}")

	def get_public_key_string(self) -> str:
		try:
			with open(self.public_key_path, "r") as key_file:
				return key_file.read().strip()
		except Exception:
			return ""

	def get_master_token(self) -> str:
		pub_key: str = self.get_public_key_string()
		token_data: dict[str, str] = {"k": pub_key, "auth": self.auth_secret}
		json_bytes: bytes = json.dumps(token_data).encode("utf-8")
		b64_bytes: bytes = base64.b64encode(json_bytes)
		return f"KairosConnect://{b64_bytes.decode('utf-8')}"

	def process_chat(self, topic: str, encrypted_payload: bytes) -> None:
		client_id: str = topic.split("/")[-1]
		cipher: Fernet | None = self.client_ciphers.get(client_id)
		if not cipher:
			return

		try:
			decrypted_string: str = cipher.decrypt(encrypted_payload).decode("utf-8")
			payload_data: dict[str, Any] = json.loads(decrypted_string)
			self.client_last_seen[client_id] = time.time()
			timestamp: float = payload_data.get("timestamp", 0.0)

			if abs(time.time() - timestamp) > MAX_TIME_DIFF_SECONDS:
				return

			if payload_data.get("command") == "PING":
				return

			text: str = payload_data.get("text", "")
			if self.on_message_callback:
				self.on_message_callback(client_id, text)
		except Exception:
			return

	def process_lwt(self, topic: str) -> None:
		client_id: str = topic.split("/")[-1]
		if client_id in self.client_ciphers:
			del self.client_ciphers[client_id]
		if client_id in self.client_last_seen:
			del self.client_last_seen[client_id]

	def prune_stale_clients(self, timeout_seconds: float = 45.0) -> None:
		now: float = time.time()
		stale_clients: list[str] = [
			cid
			for cid, last_seen in self.client_last_seen.items()
			if (now - last_seen) > timeout_seconds
		]
		for cid in stale_clients:
			if self.debug_mode:
				print(f"[WAN SERVER] Pruning timed-out client: {cid}", flush=True)
			self.client_ciphers.pop(cid, None)
			self.client_last_seen.pop(cid, None)

	def broadcast(self, text: str) -> None:
		if not self.client_ciphers:
			return

		payload: dict[str, Any] = {
			"sender": "Server",
			"text": text,
			"timestamp": time.time(),
		}
		json_payload: str = json.dumps(payload)

		for target_client, cipher in self.client_ciphers.items():
			encrypted_payload: bytes = cipher.encrypt(json_payload.encode("utf-8"))
			tx_topic: str = f"{self.tx_chat_prefix}{target_client}"
			self.client.publish(tx_topic, encrypted_payload, qos=QOS_LEVEL)
