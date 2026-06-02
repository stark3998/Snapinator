"""Generic async Cosmos DB repository."""

from typing import Any, Generic, TypeVar

from azure.cosmos.aio import ContainerProxy

T = TypeVar("T")


class BaseRepository(Generic[T]):
    def __init__(self, container: ContainerProxy) -> None:
        self._container = container

    async def get(self, item_id: str, partition_key: str) -> dict[str, Any] | None:
        try:
            return await self._container.read_item(item=item_id, partition_key=partition_key)
        except Exception:
            return None

    async def upsert(self, item: dict[str, Any]) -> dict[str, Any]:
        return await self._container.upsert_item(item)

    async def delete(self, item_id: str, partition_key: str) -> None:
        await self._container.delete_item(item=item_id, partition_key=partition_key)

    async def query(
        self,
        query: str,
        parameters: list[dict[str, Any]] | None = None,
        partition_key: str | None = None,
    ) -> list[dict[str, Any]]:
        kwargs: dict[str, Any] = {"query": query}
        if parameters:
            kwargs["parameters"] = parameters
        if partition_key:
            kwargs["partition_key"] = partition_key
        results = []
        async for item in self._container.query_items(**kwargs):
            results.append(item)
        return results
