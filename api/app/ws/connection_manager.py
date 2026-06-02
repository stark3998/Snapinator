"""WebSocket connection manager with Redis pub/sub for horizontal scaling."""

import asyncio
import json
import logging

import redis.asyncio as aioredis
from fastapi import WebSocket

logger = logging.getLogger(__name__)

PRESENCE_TTL = 30  # seconds grace window for mobile reconnect


class ConnectionManager:
    def __init__(self) -> None:
        self._connections: dict[str, WebSocket] = {}
        self._redis: aioredis.Redis | None = None
        self._pubsub: aioredis.client.PubSub | None = None
        self._listener_task: asyncio.Task | None = None

    async def start(self, redis: aioredis.Redis) -> None:
        self._redis = redis
        self._pubsub = redis.pubsub()
        await self._pubsub.psubscribe("conv:*", "presence")
        self._listener_task = asyncio.create_task(self._listen())
        logger.info("WebSocket connection manager started")

    async def stop(self) -> None:
        if self._listener_task:
            self._listener_task.cancel()
        if self._pubsub:
            await self._pubsub.close()

    async def connect(self, user_id: str, websocket: WebSocket) -> None:
        await websocket.accept()
        # Close any existing connection for this user on this instance
        if user_id in self._connections:
            try:
                await self._connections[user_id].close(code=4000)
            except Exception:
                pass
        self._connections[user_id] = websocket
        if self._redis:
            await self._redis.setex(f"presence:{user_id}", PRESENCE_TTL, "online")
            await self._redis.publish("presence", json.dumps({"type": "user.online", "user_id": user_id}))
        logger.debug("User %s connected", user_id)

    async def disconnect(self, user_id: str) -> None:
        self._connections.pop(user_id, None)
        if self._redis:
            await self._redis.setex(f"presence:{user_id}", PRESENCE_TTL, "offline")
            await self._redis.publish("presence", json.dumps({"type": "user.offline", "user_id": user_id}))
        logger.debug("User %s disconnected", user_id)

    async def send_to_user(self, user_id: str, payload: dict) -> bool:
        ws = self._connections.get(user_id)
        if not ws:
            return False
        try:
            await ws.send_json(payload)
            return True
        except Exception:
            self._connections.pop(user_id, None)
            return False

    async def publish_to_conversation(self, conversation_id: str, payload: dict) -> None:
        """Fan-out to all instances via Redis pub/sub."""
        if self._redis:
            await self._redis.publish(f"conv:{conversation_id}", json.dumps(payload))

    async def publish_presence(self, payload: dict) -> None:
        if self._redis:
            await self._redis.publish("presence", json.dumps(payload))

    async def is_online(self, user_id: str) -> bool:
        if not self._redis:
            return user_id in self._connections
        status = await self._redis.get(f"presence:{user_id}")
        return status == "online"

    async def _listen(self) -> None:
        assert self._pubsub is not None
        async for raw in self._pubsub.listen():
            if raw["type"] not in ("message", "pmessage"):
                continue
            try:
                data = json.loads(raw["data"])
                channel = raw.get("channel", raw.get("pattern", ""))
                await self._route(channel, data)
            except Exception:
                logger.exception("Error handling pub/sub message")

    async def _route(self, channel: str, data: dict) -> None:
        if channel == "presence":
            event_type = data.get("type")
            user_id = data.get("user_id", "")
            if event_type in ("user.online", "user.offline"):
                # Broadcast presence to all locally connected users
                for uid, ws in list(self._connections.items()):
                    if uid != user_id:
                        try:
                            await ws.send_json(data)
                        except Exception:
                            pass
        elif channel.startswith("conv:"):
            # Deliver to participants who are locally connected
            participant_ids: list[str] = data.get("_participants", [])
            for pid in participant_ids:
                if pid in self._connections:
                    await self.send_to_user(pid, {k: v for k, v in data.items() if k != "_participants"})


manager = ConnectionManager()
