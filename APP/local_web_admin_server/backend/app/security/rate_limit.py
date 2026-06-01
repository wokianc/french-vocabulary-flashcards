from __future__ import annotations

from collections import deque
from dataclasses import dataclass
from threading import Lock
from time import monotonic

from fastapi import HTTPException, Request, status
from fastapi.responses import JSONResponse, Response
from starlette.middleware.base import BaseHTTPMiddleware, RequestResponseEndpoint

from backend.app.config import DEFAULT_RATE_LIMIT_MAX_BUCKETS
from backend.app.security.network_boundary import UNSAFE_METHODS, is_admin_surface_path


RATE_LIMIT_DETAIL = "Too many requests. Try again later."


@dataclass(frozen=True)
class RateLimitPolicy:
    max_attempts: int
    window_seconds: float


class SlidingWindowRateLimiter:
    def __init__(self, *, max_buckets: int = DEFAULT_RATE_LIMIT_MAX_BUCKETS) -> None:
        self._attempts: dict[str, deque[float]] = {}
        self._lock = Lock()
        self._max_buckets = max(max_buckets, 1)

    def check(
        self,
        key: str,
        policy: RateLimitPolicy,
        *,
        max_buckets: int | None = None,
    ) -> None:
        now = monotonic()
        cutoff = now - policy.window_seconds
        bucket_limit = max(max_buckets or self._max_buckets, 1)
        with self._lock:
            self._prune_expired(cutoff)
            if key not in self._attempts and len(self._attempts) >= bucket_limit:
                self._evict_oldest_bucket()

            attempts = self._attempts.setdefault(key, deque())
            while attempts and attempts[0] < cutoff:
                attempts.popleft()
            if len(attempts) >= policy.max_attempts:
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail="Too many authentication attempts. Try again later.",
                )
            attempts.append(now)

    def reset(self) -> None:
        with self._lock:
            self._attempts.clear()

    def _prune_expired(self, cutoff: float) -> None:
        for bucket_key in list(self._attempts):
            attempts = self._attempts[bucket_key]
            while attempts and attempts[0] < cutoff:
                attempts.popleft()
            if not attempts:
                del self._attempts[bucket_key]

    def _evict_oldest_bucket(self) -> None:
        oldest_key: str | None = None
        oldest_seen_at = float("inf")
        for bucket_key, attempts in self._attempts.items():
            if attempts and attempts[0] < oldest_seen_at:
                oldest_key = bucket_key
                oldest_seen_at = attempts[0]
        if oldest_key is not None:
            del self._attempts[oldest_key]


auth_rate_limiter = SlidingWindowRateLimiter()


def check_auth_rate_limit(request: Request, *, action: str, account_key: str) -> None:
    settings = getattr(request.app.state, "settings", None)
    policy = RateLimitPolicy(
        max_attempts=int(getattr(settings, "rate_limit_auth_per_window", 120)),
        window_seconds=float(getattr(settings, "rate_limit_window_seconds", 60)),
    )
    client_host = request.client.host if request.client else "unknown"
    normalized_account = account_key.strip().lower() or "unknown"
    auth_rate_limiter.check(
        f"{action}:{client_host}:{normalized_account}",
        policy,
        max_buckets=int(
            getattr(settings, "rate_limit_max_buckets", DEFAULT_RATE_LIMIT_MAX_BUCKETS)
        ),
    )


def reset_rate_limiters_for_tests() -> None:
    auth_rate_limiter.reset()


@dataclass
class _RequestWindow:
    reset_at: float
    count: int = 0


class RateLimitMiddleware(BaseHTTPMiddleware):
    def __init__(self, app):
        super().__init__(app)
        self._windows: dict[tuple[str, str], _RequestWindow] = {}

    async def dispatch(
        self,
        request: Request,
        call_next: RequestResponseEndpoint,
    ) -> Response:
        if request.method.upper() == "OPTIONS":
            return await call_next(request)

        bucket = _bucket_for_request(request)
        if bucket is None:
            return await call_next(request)

        limit = _limit_for_bucket(request, bucket)
        if limit <= 0:
            return await call_next(request)

        now = monotonic()
        window_seconds = max(
            int(getattr(request.app.state.settings, "rate_limit_window_seconds", 60)),
            1,
        )
        max_buckets = max(
            int(
                getattr(
                    request.app.state.settings,
                    "rate_limit_max_buckets",
                    DEFAULT_RATE_LIMIT_MAX_BUCKETS,
                )
            ),
            1,
        )
        self._prune_windows(now=now, max_buckets=max_buckets)
        key = (_client_key(request), bucket)
        window = self._windows.get(key)
        if window is None or now >= window.reset_at:
            window = _RequestWindow(reset_at=now + window_seconds, count=0)
            self._windows[key] = window
        self._prune_windows(now=now, max_buckets=max_buckets, protected_key=key)

        window.count += 1
        if window.count <= limit:
            return await call_next(request)

        retry_after = max(int(window.reset_at - now), 1)
        return JSONResponse(
            {"detail": _detail_for_bucket(bucket)},
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            headers={"Retry-After": str(retry_after)},
        )

    def prune_for_tests(self, *, now: float, max_buckets: int) -> None:
        self._prune_windows(now=now, max_buckets=max_buckets)

    def _prune_windows(
        self,
        *,
        now: float,
        max_buckets: int,
        protected_key: tuple[str, str] | None = None,
    ) -> None:
        expired_keys = [
            key for key, window in self._windows.items() if now >= window.reset_at
        ]
        for key in expired_keys:
            self._windows.pop(key, None)

        overflow_count = len(self._windows) - max_buckets
        if overflow_count <= 0:
            return

        oldest_keys = sorted(
            (key for key in self._windows if key != protected_key),
            key=lambda key: self._windows[key].reset_at,
        )[:overflow_count]
        for key in oldest_keys:
            self._windows.pop(key, None)


def _bucket_for_request(request: Request) -> str | None:
    path = request.url.path.rstrip("/") or "/"
    method = request.method.upper()

    if path.startswith(("/api/auth", "/api/mobile/auth")):
        return "auth"
    if path.startswith(("/api/sync", "/api/mobile/sync")):
        return "sync"
    if method in UNSAFE_METHODS and is_admin_surface_path(path):
        return "admin"
    return None


def _limit_for_bucket(request: Request, bucket: str) -> int:
    settings = request.app.state.settings
    if bucket == "auth":
        return int(getattr(settings, "rate_limit_auth_per_window", 120))
    if bucket == "sync":
        return int(getattr(settings, "rate_limit_sync_per_window", 600))
    if bucket == "admin":
        return int(getattr(settings, "rate_limit_admin_per_window", 240))
    return 0


def _detail_for_bucket(bucket: str) -> str:
    if bucket == "auth":
        return "Too many authentication attempts. Try again later."
    return RATE_LIMIT_DETAIL


def _client_key(request: Request) -> str:
    if not request.client:
        return "unknown"
    return request.client.host or "unknown"
