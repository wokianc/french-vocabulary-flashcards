from __future__ import annotations

import base64
import hashlib
import hmac
import secrets
from dataclasses import dataclass


PBKDF2_ITERATIONS = 390_000
PASSWORD_ALGORITHM = f"pbkdf2_sha256_{PBKDF2_ITERATIONS}"


@dataclass(frozen=True)
class StoredPassword:
    password_hash: str
    password_salt: str
    password_algorithm: str


def hash_password(password: str) -> StoredPassword:
    salt = secrets.token_bytes(32)
    digest = _derive_password_hash(password, salt, PBKDF2_ITERATIONS)
    return StoredPassword(
        password_hash=_encode(digest),
        password_salt=_encode(salt),
        password_algorithm=PASSWORD_ALGORITHM,
    )


def verify_password(
    password: str,
    stored_hash: str,
    stored_salt: str,
    stored_algorithm: str,
) -> bool:
    prefix = "pbkdf2_sha256_"
    if not stored_algorithm.startswith(prefix):
        return False

    try:
        iterations = int(stored_algorithm.removeprefix(prefix))
        salt = _decode(stored_salt)
        expected_hash = _decode(stored_hash)
    except (ValueError, TypeError):
        return False

    candidate_hash = _derive_password_hash(password, salt, iterations)
    return hmac.compare_digest(candidate_hash, expected_hash)


def _derive_password_hash(password: str, salt: bytes, iterations: int) -> bytes:
    return hashlib.pbkdf2_hmac(
        "sha256",
        password.encode("utf-8"),
        salt,
        iterations,
        dklen=32,
    )


def _encode(value: bytes) -> str:
    return base64.urlsafe_b64encode(value).decode("ascii")


def _decode(value: str) -> bytes:
    return base64.urlsafe_b64decode(value.encode("ascii"))
