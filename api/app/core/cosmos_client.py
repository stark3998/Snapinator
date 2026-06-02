"""Cosmos DB async client factory — managed identity auth."""

from azure.cosmos.aio import CosmosClient, DatabaseProxy
from azure.identity.aio import DefaultAzureCredential

_client: CosmosClient | None = None
_db: DatabaseProxy | None = None


async def init_cosmos(endpoint: str, database: str) -> None:
    global _client, _db
    credential = DefaultAzureCredential()
    _client = CosmosClient(url=endpoint, credential=credential)
    _db = _client.get_database_client(database)


async def get_database() -> DatabaseProxy:
    if _db is None:
        raise RuntimeError("Cosmos DB not initialized")
    return _db


async def close_cosmos() -> None:
    if _client:
        await _client.close()
