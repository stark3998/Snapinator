from datetime import UTC, datetime
from typing import Any

from .base import BaseRepository


class UserRepository(BaseRepository):
    async def get_by_id(self, user_id: str) -> dict[str, Any] | None:
        return await self.get(user_id, user_id)

    async def get_by_email(self, email: str) -> dict[str, Any] | None:
        results = await self.query(
            "SELECT * FROM c WHERE c.email = @email",
            parameters=[{"name": "@email", "value": email}],
        )
        return results[0] if results else None

    async def upsert_user(self, user_id: str, email: str, display_name: str) -> dict[str, Any]:
        now = datetime.now(UTC).isoformat()
        existing = await self.get_by_id(user_id)
        if existing:
            return existing
        item = {
            "id": user_id,
            "email": email,
            "display_name": display_name,
            "public_key_p256": None,
            "apns_device_token": None,
            "web_push_endpoint": None,
            "created_at": now,
            "updated_at": now,
        }
        return await self.upsert(item)

    async def update_public_key(self, user_id: str, public_key_p256: str) -> None:
        user = await self.get_by_id(user_id)
        if user:
            user["public_key_p256"] = public_key_p256
            user["updated_at"] = datetime.now(UTC).isoformat()
            await self.upsert(user)

    async def update_push_tokens(self, user_id: str, **kwargs: str | None) -> None:
        user = await self.get_by_id(user_id)
        if user:
            user.update(kwargs)
            user["updated_at"] = datetime.now(UTC).isoformat()
            await self.upsert(user)
