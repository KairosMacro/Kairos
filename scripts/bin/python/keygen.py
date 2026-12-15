import os
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.hazmat.primitives import serialization

script_dir = os.path.dirname(os.path.abspath(__file__))
priv_path = os.path.join(script_dir, "server_private.pem")
pub_path = os.path.join(script_dir, "server_public.pem")

if not os.path.exists(priv_path) or not os.path.exists(pub_path):
	priv = rsa.generate_private_key(65537, 2048)
	with open(priv_path, "wb") as f:
		f.write(
			priv.private_bytes(
				encoding=serialization.Encoding.PEM,
				format=serialization.PrivateFormat.TraditionalOpenSSL,
				encryption_algorithm=serialization.NoEncryption(),
			)
		)
	pub = priv.public_key()
	with open(pub_path, "wb") as f:
		f.write(
			pub.public_bytes(
				encoding=serialization.Encoding.PEM,
				format=serialization.PublicFormat.SubjectPublicKeyInfo,
			)
		)
print("OK")
