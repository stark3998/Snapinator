from datetime import datetime
from typing import Literal

from pydantic import BaseModel, Field


class TextMessageCreate(BaseModel):
    conversation_id: str
    message_id: str = Field(description="Client-generated UUID for dedup")
    ciphertext_b64: str
    encrypted_aes_key_recipient: str
    sender_ephemeral_pub: str
    iv_b64: str


class SnapMessageCreate(BaseModel):
    conversation_id: str
    snap_id: str
    blob_url: str
    encrypted_aes_key_recipient: str
    sender_ephemeral_pub: str
    iv_b64: str


class MessageRead(BaseModel):
    id: str
    conversation_id: str
    sender_id: str
    message_type: Literal["text", "snap"]
    # Text fields (null for snaps)
    ciphertext_b64: str | None = None
    encrypted_aes_key_recipient: str | None = None
    sender_ephemeral_pub: str | None = None
    iv_b64: str | None = None
    # Snap fields (null for text)
    blob_url: str | None = None
    sent_at: datetime
