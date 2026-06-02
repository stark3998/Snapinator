from datetime import datetime
from typing import Any, Literal

from pydantic import BaseModel


class WSEnvelope(BaseModel):
    type: str
    message_id: str
    timestamp: datetime
    payload: dict[str, Any]


class SnapNewPayload(BaseModel):
    conversation_id: str
    message_id: str
    sender_id: str
    sent_at: datetime


class MessageNewPayload(BaseModel):
    conversation_id: str
    message_id: str
    sender_id: str
    message_type: Literal["text", "snap"]
    ciphertext_b64: str | None = None
    encrypted_aes_key_recipient: str | None = None
    sender_ephemeral_pub: str | None = None
    iv_b64: str | None = None
    blob_url: str | None = None
    sent_at: datetime


class TypingPayload(BaseModel):
    conversation_id: str
    user_id: str


class PresencePayload(BaseModel):
    user_id: str
