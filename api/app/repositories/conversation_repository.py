from datetime import UTC, datetime
from typing import Any

from .base import BaseRepository


class ConversationRepository(BaseRepository):
    @staticmethod
    def _participant_key(uid_a: str, uid_b: str) -> str:
        return "#".join(sorted([uid_a, uid_b]))

    async def get_or_create(self, user_a: str, user_b: str) -> dict[str, Any]:
        key = self._participant_key(user_a, user_b)
        results = await self.query(
            "SELECT * FROM c WHERE c.participant_key = @key",
            parameters=[{"name": "@key", "value": key}],
        )
        if results:
            return results[0]

        import uuid
        now = datetime.now(UTC).isoformat()
        item = {
            "id": str(uuid.uuid4()),
            "participant_ids": sorted([user_a, user_b]),
            "participant_key": key,
            "created_at": now,
            "last_message_at": None,
            "last_message_preview": None,
        }
        return await self.upsert(item)

    async def get_for_user(self, user_id: str) -> list[dict[str, Any]]:
        return await self.query(
            "SELECT * FROM c WHERE ARRAY_CONTAINS(c.participant_ids, @uid) ORDER BY c.last_message_at DESC",
            parameters=[{"name": "@uid", "value": user_id}],
        )

    async def touch(self, conversation_id: str) -> None:
        conv = await self.get(conversation_id, conversation_id)
        if conv:
            conv["last_message_at"] = datetime.now(UTC).isoformat()
            await self.upsert(conv)
