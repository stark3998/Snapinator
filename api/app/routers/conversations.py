from fastapi import APIRouter, Depends, HTTPException, status

from app.dependencies import get_conversation_repo, get_current_user_id, get_user_repo
from app.models.conversation import ConversationCreate, ConversationRead
from app.repositories.conversation_repository import ConversationRepository
from app.repositories.user_repository import UserRepository

router = APIRouter(prefix="/conversations", tags=["conversations"])


@router.post("", response_model=ConversationRead, status_code=status.HTTP_201_CREATED)
async def create_or_get_conversation(
    body: ConversationCreate,
    user_id: str = Depends(get_current_user_id),
    conv_repo: ConversationRepository = Depends(get_conversation_repo),
    user_repo: UserRepository = Depends(get_user_repo),
):
    if body.participant_id == user_id:
        raise HTTPException(status_code=400, detail="Cannot start a conversation with yourself")

    other = await user_repo.get_by_id(body.participant_id)
    if not other:
        raise HTTPException(status_code=404, detail="Participant not found")

    conv = await conv_repo.get_or_create(user_id, body.participant_id)
    return conv


@router.get("", response_model=list[ConversationRead])
async def list_conversations(
    user_id: str = Depends(get_current_user_id),
    repo: ConversationRepository = Depends(get_conversation_repo),
):
    return await repo.get_for_user(user_id)


@router.get("/{conversation_id}", response_model=ConversationRead)
async def get_conversation(
    conversation_id: str,
    user_id: str = Depends(get_current_user_id),
    repo: ConversationRepository = Depends(get_conversation_repo),
):
    conv = await repo.get(conversation_id, conversation_id)
    if not conv:
        raise HTTPException(status_code=404, detail="Conversation not found")
    if user_id not in conv["participant_ids"]:
        raise HTTPException(status_code=403, detail="Not a participant")
    return conv
