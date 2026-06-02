"""Shared FastAPI dependencies."""

from fastapi import Depends, HTTPException, Request, status
from azure.cosmos.aio import DatabaseProxy
import redis.asyncio as aioredis

from app.core.cosmos_client import get_database
from app.core.redis_client import get_redis
from app.repositories.user_repository import UserRepository
from app.repositories.conversation_repository import ConversationRepository
from app.repositories.message_repository import MessageRepository


def get_current_user_id(request: Request) -> str:
    user_id: str | None = getattr(request.state, "user_id", None)
    if not user_id:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Not authenticated")
    return user_id


async def get_user_repo(db: DatabaseProxy = Depends(get_database)) -> UserRepository:
    return UserRepository(db.get_container_client("users"))


async def get_conversation_repo(db: DatabaseProxy = Depends(get_database)) -> ConversationRepository:
    return ConversationRepository(db.get_container_client("conversations"))


async def get_message_repo(db: DatabaseProxy = Depends(get_database)) -> MessageRepository:
    return MessageRepository(db.get_container_client("messages"))
