"""Azure Blob Storage client — SAS token generation, managed identity auth."""

from datetime import UTC, datetime, timedelta

from azure.identity.aio import DefaultAzureCredential
from azure.storage.blob.aio import BlobServiceClient
from azure.storage.blob import (
    BlobSasPermissions,
    UserDelegationKey,
    generate_blob_sas,
)

_service_client: BlobServiceClient | None = None
_account_name: str = ""


async def init_blob(account_url: str) -> None:
    global _service_client, _account_name
    credential = DefaultAzureCredential()
    _service_client = BlobServiceClient(account_url=account_url, credential=credential)
    _account_name = account_url.split("//")[1].split(".")[0]


async def close_blob() -> None:
    if _service_client:
        await _service_client.close()


async def _get_user_delegation_key() -> UserDelegationKey:
    assert _service_client is not None
    start = datetime.now(UTC) - timedelta(minutes=1)
    expiry = datetime.now(UTC) + timedelta(hours=1)
    return await _service_client.get_user_delegation_key(start, expiry)


async def get_upload_sas(container: str, blob_name: str, ttl_minutes: int = 5) -> str:
    """Return a write-only SAS URL for direct client upload."""
    assert _service_client is not None
    udk = await _get_user_delegation_key()
    expiry = datetime.now(UTC) + timedelta(minutes=ttl_minutes)
    token = generate_blob_sas(
        account_name=_account_name,
        container_name=container,
        blob_name=blob_name,
        user_delegation_key=udk,
        permission=BlobSasPermissions(write=True, create=True),
        expiry=expiry,
    )
    base_url = f"https://{_account_name}.blob.core.windows.net"
    return f"{base_url}/{container}/{blob_name}?{token}"


async def get_download_sas(container: str, blob_name: str, ttl_minutes: int = 15) -> str:
    """Return a read-only SAS URL for client download."""
    assert _service_client is not None
    udk = await _get_user_delegation_key()
    expiry = datetime.now(UTC) + timedelta(minutes=ttl_minutes)
    token = generate_blob_sas(
        account_name=_account_name,
        container_name=container,
        blob_name=blob_name,
        user_delegation_key=udk,
        permission=BlobSasPermissions(read=True),
        expiry=expiry,
    )
    base_url = f"https://{_account_name}.blob.core.windows.net"
    return f"{base_url}/{container}/{blob_name}?{token}"


def blob_permanent_url(container: str, blob_name: str) -> str:
    """Permanent URL (no SAS) — stored in DB; SAS issued on demand."""
    return f"https://{_account_name}.blob.core.windows.net/{container}/{blob_name}"


async def ensure_container(container: str) -> None:
    assert _service_client is not None
    container_client = _service_client.get_container_client(container)
    try:
        await container_client.create_container()
    except Exception:
        pass  # already exists
