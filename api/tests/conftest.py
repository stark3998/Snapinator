"""Pytest fixtures — test app, mock Redis, mock Cosmos."""

import pytest
from fastapi.testclient import TestClient
from unittest.mock import AsyncMock, MagicMock, patch
import fakeredis.aioredis


@pytest.fixture
def fake_redis():
    return fakeredis.aioredis.FakeRedis(decode_responses=True)


@pytest.fixture
def mock_cosmos_db():
    db = AsyncMock()
    db.get_container_client.return_value = AsyncMock()
    return db


@pytest.fixture
def mock_b2c_claims():
    return {
        "oid": "test-user-id",
        "email": "test@example.com",
        "name": "Test User",
        "tfp": "B2C_1_signupsignin",
        "aud": "test-client-id",
        "exp": 9999999999,
    }


@pytest.fixture
def client(fake_redis, mock_cosmos_db, mock_b2c_claims):
    with (
        patch("app.core.redis_client._pool", fake_redis),
        patch("app.core.cosmos_client._db", mock_cosmos_db),
        patch("app.core.b2c_validator.validate_token", AsyncMock(return_value=mock_b2c_claims)),
        patch("app.core.blob_client._service_client", AsyncMock()),
        patch("app.core.blob_client._account_name", "testaccount"),
    ):
        from app.main import app
        with TestClient(app) as c:
            yield c
