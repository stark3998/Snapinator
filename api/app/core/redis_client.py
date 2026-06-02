"""Async Redis connection pool."""

import redis.asyncio as aioredis

_pool: aioredis.Redis | None = None


async def init_redis(url: str) -> None:
    global _pool
    _pool = aioredis.from_url(url, decode_responses=True, socket_connect_timeout=5)


async def get_redis() -> aioredis.Redis:
    if _pool is None:
        raise RuntimeError("Redis not initialized")
    return _pool


async def close_redis() -> None:
    if _pool:
        await _pool.aclose()
