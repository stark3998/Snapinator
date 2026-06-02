from pydantic import BaseModel


class SnapUploadUrlRequest(BaseModel):
    snap_id: str
    conversation_id: str


class SnapUploadUrlResponse(BaseModel):
    snap_id: str
    upload_url: str  # SAS write URL, 5-min TTL


class SnapRead(BaseModel):
    snap_id: str
    blob_sas_url: str  # SAS read URL, 15-min TTL
    encrypted_aes_key_recipient: str
    sender_ephemeral_pub: str
    iv_b64: str
    sender_id: str
