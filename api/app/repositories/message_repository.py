from datetime import UTC, datetime
from typing import Any

from .base import BaseRepository


class MessageRepository(BaseRepository):
    async def save_text_message(
        self,
        message_id: str,
        conversation_id: str,
        sender_id: str,
        ciphertext_b64: str,
        encrypted_aes_key_recipient: str,
        sender_ephemeral_pub: str,
        iv_b64: str,
    ) -> dict[str, Any]:
        item = {
            "id": message_id,
            "conversation_id": conversation_id,
            "sender_id": sender_id,
            "message_type": "text",
            "ciphertext_b64": ciphertext_b64,
            "encrypted_aes_key_recipient": encrypted_aes_key_recipient,
            "sender_ephemeral_pub": sender_ephemeral_pub,
            "iv_b64": iv_b64,
            "sent_at": datetime.now(UTC).isoformat(),
        }
        return await self.upsert(item)

    async def save_snap_message(
        self,
        snap_id: str,
        conversation_id: str,
        sender_id: str,
        blob_url: str,
        encrypted_aes_key_recipient: str,
        sender_ephemeral_pub: str,
        iv_b64: str,
    ) -> dict[str, Any]:
        item = {
            "id": snap_id,
            "conversation_id": conversation_id,
            "sender_id": sender_id,
            "message_type": "snap",
            "blob_url": blob_url,
            "encrypted_aes_key_recipient": encrypted_aes_key_recipient,
            "sender_ephemeral_pub": sender_ephemeral_pub,
            "iv_b64": iv_b64,
            "sent_at": datetime.now(UTC).isoformat(),
        }
        return await self.upsert(item)

    async def get_for_conversation(
        self, conversation_id: str, limit: int = 50, before: str | None = None
    ) -> list[dict[str, Any]]:
        if before:
            return await self.query(
                "SELECT * FROM c WHERE c.conversation_id = @cid AND c.sent_at < @before ORDER BY c.sent_at DESC OFFSET 0 LIMIT @limit",
                parameters=[
                    {"name": "@cid", "value": conversation_id},
                    {"name": "@before", "value": before},
                    {"name": "@limit", "value": limit},
                ],
                partition_key=conversation_id,
            )
        return await self.query(
            "SELECT * FROM c WHERE c.conversation_id = @cid ORDER BY c.sent_at DESC OFFSET 0 LIMIT @limit",
            parameters=[
                {"name": "@cid", "value": conversation_id},
                {"name": "@limit", "value": limit},
            ],
            partition_key=conversation_id,
        )

    async def get_snap(self, snap_id: str, conversation_id: str) -> dict[str, Any] | None:
        return await self.get(snap_id, conversation_id)
