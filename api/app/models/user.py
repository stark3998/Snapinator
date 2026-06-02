from datetime import datetime

from pydantic import BaseModel, EmailStr, Field


class UserCreate(BaseModel):
    email: EmailStr
    display_name: str = Field(min_length=1, max_length=50)


class UserUpdate(BaseModel):
    display_name: str | None = Field(default=None, min_length=1, max_length=50)
    avatar_blob_url: str | None = None
    apns_device_token: str | None = None
    web_push_endpoint: str | None = None
    web_push_p256dh: str | None = None
    web_push_auth: str | None = None


class UserRead(BaseModel):
    id: str
    email: str
    display_name: str
    avatar_blob_url: str | None = None
    public_key_p256: str | None = None
    created_at: datetime


class KeyBundle(BaseModel):
    device_id: str
    public_key_p256: str = Field(description="Base64-encoded P-256 public key (X9.63 format)")
    signature: str = Field(description="Base64-encoded ECDSA signature over (public_key + timestamp)")
    timestamp: datetime
