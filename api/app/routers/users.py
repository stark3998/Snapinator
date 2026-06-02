from fastapi import APIRouter, Depends, HTTPException, status

from app.dependencies import get_current_user_id, get_user_repo
from app.models.user import KeyBundle, UserRead, UserUpdate
from app.repositories.user_repository import UserRepository

router = APIRouter(prefix="/users", tags=["users"])


@router.get("/me", response_model=UserRead)
async def get_me(
    user_id: str = Depends(get_current_user_id),
    repo: UserRepository = Depends(get_user_repo),
):
    user = await repo.get_by_id(user_id)
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
    return user


@router.patch("/me", response_model=UserRead)
async def update_me(
    body: UserUpdate,
    user_id: str = Depends(get_current_user_id),
    repo: UserRepository = Depends(get_user_repo),
):
    user = await repo.get_by_id(user_id)
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    update = body.model_dump(exclude_none=True)
    user.update(update)
    updated = await repo.upsert(user)
    return updated


@router.get("/{user_id}", response_model=UserRead)
async def get_user(
    user_id: str,
    _: str = Depends(get_current_user_id),
    repo: UserRepository = Depends(get_user_repo),
):
    user = await repo.get_by_id(user_id)
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    return user


@router.get("/{user_id}/keys", response_model=list[KeyBundle])
async def get_user_keys(
    user_id: str,
    _: str = Depends(get_current_user_id),
    repo: UserRepository = Depends(get_user_repo),
):
    """Return all public key bundles for a user (one per device)."""
    user = await repo.get_by_id(user_id)
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    key_bundles: list[dict] = user.get("key_bundles", [])
    return key_bundles


@router.post("/me/keys", status_code=status.HTTP_204_NO_CONTENT)
async def register_key(
    bundle: KeyBundle,
    user_id: str = Depends(get_current_user_id),
    repo: UserRepository = Depends(get_user_repo),
):
    """Register or update the calling device's public key bundle."""
    user = await repo.get_by_id(user_id)
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    bundles: list[dict] = user.get("key_bundles", [])
    # Replace if same device_id, else append
    bundles = [b for b in bundles if b.get("device_id") != bundle.device_id]
    bundles.append(bundle.model_dump())
    user["key_bundles"] = bundles
    user["public_key_p256"] = bundle.public_key_p256  # primary key for quick lookup
    await repo.upsert(user)
