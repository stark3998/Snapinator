import uuid

from fastapi import APIRouter, Depends, HTTPException

from app.dependencies import (
    get_conversation_repo,
    get_current_user_id,
    get_message_repo,
)
from app.models.message import MessageRead, TextMessageCreate
from app.repositories.conversation_repository import ConversationRepository
from app.repositories.message_repository import MessageRepository
from app.ws.connection_manager import manager
from app.core.notification_client import send_to_user

router = APIRouter(prefix="/messages", tags=["messages"])


async def _assert_participant(conv_id: str, user_id: str, conv_repo: ConversationRepository) -> list[str]:
    conv = await conv_repo.get(conv_id, conv_id)
    if not conv:
        raise HTTPException(status_code=404, detail="Conversation not found")
    if user_id not in conv["participant_ids"]:
        raise HTTPException(status_code=403, detail="Not a participant")
    return conv["participant_ids"]


@router.post("", response_model=MessageRead, status_code=201)
async def send_message(
    body: TextMessageCreate,
    user_id: str = Depends(get_current_user_id),
    msg_repo: MessageRepository = Depends(get_message_repo),
    conv_repo: ConversationRepository = Depends(get_conversation_repo),
):
    participants = await _assert_participant(body.conversation_id, user_id, conv_repo)

    msg_id = body.message_id or str(uuid.uuid4())
    saved = await msg_repo.save_text_message(
        message_id=msg_id,
        conversation_id=body.conversation_id,
        sender_id=user_id,
        ciphertext_b64=body.ciphertext_b64,
        encrypted_aes_key_recipient=body.encrypted_aes_key_recipient,
        sender_ephemeral_pub=body.sender_ephemeral_pub,
        iv_b64=body.iv_b64,
    )
    await conv_repo.touch(body.conversation_id)

    ws_payload = {
        "type": "message.new",
        "payload": {
            "conversation_id": body.conversation_id,
            "message_id": msg_id,
            "sender_id": user_id,
            "message_type": "text",
            "ciphertext_b64": body.ciphertext_b64,
            "encrypted_aes_key_recipient": body.encrypted_aes_key_recipient,
            "sender_ephemeral_pub": body.sender_ephemeral_pub,
            "iv_b64": body.iv_b64,
            "sent_at": saved["sent_at"],
        },
        "_participants": participants,
    }
    await manager.publish_to_conversation(body.conversation_id, ws_payload)

    recipient_id = next(p for p in participants if p != user_id)
    if not await manager.is_online(recipient_id):
        await send_to_user(recipient_id, body.conversation_id, user_id)

    return saved


@router.get("/{conversation_id}", response_model=list[MessageRead])
async def get_messages(
    conversation_id: str,
    limit: int = 50,
    before: str | None = None,
    user_id: str = Depends(get_current_user_id),
    msg_repo: MessageRepository = Depends(get_message_repo),
    conv_repo: ConversationRepository = Depends(get_conversation_repo),
):
    await _assert_participant(conversation_id, user_id, conv_repo)
    return await msg_repo.get_for_conversation(conversation_id, limit=limit, before=before)
