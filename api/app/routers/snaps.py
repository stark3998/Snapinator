from fastapi import APIRouter, Depends, HTTPException

from app.core import blob_client
from app.dependencies import (
    get_conversation_repo,
    get_current_user_id,
    get_message_repo,
)
from app.models.message import SnapMessageCreate
from app.models.snap import SnapRead, SnapUploadUrlRequest, SnapUploadUrlResponse
from app.repositories.conversation_repository import ConversationRepository
from app.repositories.message_repository import MessageRepository
from app.ws.connection_manager import manager
from app.core.notification_client import send_to_user

router = APIRouter(prefix="/snaps", tags=["snaps"])


@router.post("/upload-url", response_model=SnapUploadUrlResponse)
async def get_upload_url(
    body: SnapUploadUrlRequest,
    user_id: str = Depends(get_current_user_id),
    conv_repo: ConversationRepository = Depends(get_conversation_repo),
):
    conv = await conv_repo.get(body.conversation_id, body.conversation_id)
    if not conv or user_id not in conv["participant_ids"]:
        raise HTTPException(status_code=403, detail="Not a participant")

    container = f"snaps-{body.conversation_id}"
    await blob_client.ensure_container(container)
    upload_url = await blob_client.get_upload_sas(container, body.snap_id, ttl_minutes=5)
    return SnapUploadUrlResponse(snap_id=body.snap_id, upload_url=upload_url)


@router.post("", status_code=201)
async def register_snap(
    body: SnapMessageCreate,
    user_id: str = Depends(get_current_user_id),
    msg_repo: MessageRepository = Depends(get_message_repo),
    conv_repo: ConversationRepository = Depends(get_conversation_repo),
):
    conv = await conv_repo.get(body.conversation_id, body.conversation_id)
    if not conv or user_id not in conv["participant_ids"]:
        raise HTTPException(status_code=403, detail="Not a participant")

    saved = await msg_repo.save_snap_message(
        snap_id=body.snap_id,
        conversation_id=body.conversation_id,
        sender_id=user_id,
        blob_url=body.blob_url,
        encrypted_aes_key_recipient=body.encrypted_aes_key_recipient,
        sender_ephemeral_pub=body.sender_ephemeral_pub,
        iv_b64=body.iv_b64,
    )
    await conv_repo.touch(body.conversation_id)

    participants: list[str] = conv["participant_ids"]
    ws_payload = {
        "type": "snap.new",
        "payload": {
            "conversation_id": body.conversation_id,
            "message_id": body.snap_id,
            "sender_id": user_id,
            "sent_at": saved["sent_at"],
        },
        "_participants": participants,
    }
    await manager.publish_to_conversation(body.conversation_id, ws_payload)

    recipient_id = next(p for p in participants if p != user_id)
    if not await manager.is_online(recipient_id):
        await send_to_user(recipient_id, body.conversation_id, user_id)

    return saved


@router.get("/{snap_id}", response_model=SnapRead)
async def get_snap(
    snap_id: str,
    conversation_id: str,
    user_id: str = Depends(get_current_user_id),
    msg_repo: MessageRepository = Depends(get_message_repo),
    conv_repo: ConversationRepository = Depends(get_conversation_repo),
):
    conv = await conv_repo.get(conversation_id, conversation_id)
    if not conv or user_id not in conv["participant_ids"]:
        raise HTTPException(status_code=403, detail="Not a participant")

    snap = await msg_repo.get_snap(snap_id, conversation_id)
    if not snap:
        raise HTTPException(status_code=404, detail="Snap not found")

    container = f"snaps-{conversation_id}"
    blob_name = snap_id
    sas_url = await blob_client.get_download_sas(container, blob_name, ttl_minutes=15)

    return SnapRead(
        snap_id=snap_id,
        blob_sas_url=sas_url,
        encrypted_aes_key_recipient=snap["encrypted_aes_key_recipient"],
        sender_ephemeral_pub=snap["sender_ephemeral_pub"],
        iv_b64=snap["iv_b64"],
        sender_id=snap["sender_id"],
    )
