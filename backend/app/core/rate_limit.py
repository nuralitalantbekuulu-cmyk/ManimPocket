"""In-memory sliding-window rate limiter for ManimPocket API endpoints.

In production, swap this backing store with Redis sorted sets (ZREMRANGEBYSCORE/ZADD).
"""

from __future__ import annotations

import math
import time
from collections import defaultdict, deque
from threading import Lock

from fastapi import HTTPException, status


class SlidingWindowRateLimiter:
    """Thread-safe sliding-window limiter keyed by client IP or user ID."""

    def __init__(self, *, max_requests: int, window_seconds: float) -> None:
        self.max_requests = max_requests
        self.window_seconds = window_seconds
        self._hits: dict[str, deque[float]] = defaultdict(deque)
        self._lock = Lock()

    def check(self, key: str, *, now: float | None = None) -> None:
        current = time.monotonic() if now is None else now
        cutoff = current - self.window_seconds

        with self._lock:
            bucket = self._hits[key]
            while bucket and bucket[0] <= cutoff:
                bucket.popleft()

            if len(bucket) >= self.max_requests:
                retry_after = max(
                    1,
                    math.ceil(self.window_seconds - (current - bucket[0])),
                )
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail=(
                        f"Превышен лимит запросов ({self.max_requests} за "
                        f"{int(self.window_seconds)}с). Повторите через {retry_after}с."
                    ),
                    headers={"Retry-After": str(retry_after)},
                )

            bucket.append(current)

    def reset(self) -> None:
        with self._lock:
            self._hits.clear()
