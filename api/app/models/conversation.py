from datetime import datetime

from pydantic import BaseModel


class ConversationCreate(BaseModel):
    participant_id: str  # the other user's ID


class ConversationRead(BaseModel):
    id: str
    participant_ids: list[str]
    participant_key: str
    created_at: datetime
    last_message_at: datetime | None = None
