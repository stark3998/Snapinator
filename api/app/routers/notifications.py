from fastapi import APIRouter, Depends, status
from pydantic import BaseModel

from app.dependencies import get_current_user_id, get_user_repo
from app.repositories.user_repository import UserRepository

router = APIRouter(prefix="/notifications", tags=["notifications"])


class NotificationRegistration(BaseModel):
    platform: str  # "apns" or "web_push"
    device_token: str | None = None
    web_push_endpoint: str | None = None
    web_push_p256dh: str | None = None
    web_push_auth: str | None = None


@router.post("/register", status_code=status.HTTP_204_NO_CONTENT)
async def register_push(
    body: NotificationRegistration,
    user_id: str = Depends(get_current_user_id),
    repo: UserRepository = Depends(get_user_repo),
):
    updates: dict = {}
    if body.platform == "apns" and body.device_token:
        updates["apns_device_token"] = body.device_token
    elif body.platform == "web_push":
        updates.update(
            web_push_endpoint=body.web_push_endpoint,
            web_push_p256dh=body.web_push_p256dh,
            web_push_auth=body.web_push_auth,
        )
    if updates:
        await repo.update_push_tokens(user_id, **updates)


@router.delete("/register", status_code=status.HTTP_204_NO_CONTENT)
async def deregister_push(
    user_id: str = Depends(get_current_user_id),
    repo: UserRepository = Depends(get_user_repo),
):
    await repo.update_push_tokens(
        user_id,
        apns_device_token=None,
        web_push_endpoint=None,
        web_push_p256dh=None,
        web_push_auth=None,
    )
