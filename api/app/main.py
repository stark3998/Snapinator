"""FastAPI application factory with lifespan dependency wiring."""

import asyncio
import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from slowapi import Limiter, _rate_limit_exceeded_handler
from slowapi.errors import RateLimitExceeded
from slowapi.util import get_remote_address

from app.config import get_settings
from app.core import b2c_validator, blob_client, cosmos_client, notification_client, redis_client
from app.middleware.auth import B2CAuthMiddleware
from app.middleware.security_headers import SecurityHeadersMiddleware
from app.routers import conversations, messages, notifications, snaps, users, ws
from app.ws.connection_manager import manager

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s %(message)s")
logger = logging.getLogger(__name__)

limiter = Limiter(key_func=get_remote_address)


@asynccontextmanager
async def lifespan(app: FastAPI):
    settings = get_settings()

    await redis_client.init_redis(settings.redis_url)
    redis = await redis_client.get_redis()

    await cosmos_client.init_cosmos(settings.cosmos_endpoint, settings.cosmos_database)
    await blob_client.init_blob(settings.blob_account_url)

    await b2c_validator.initialize(
        discovery_url=settings.b2c_discovery_url,
        client_id=settings.b2c_client_id,
        user_flow=settings.b2c_user_flow,
    )
    asyncio.create_task(b2c_validator.refresh_jwks_periodically(interval=3600))

    notification_client.init_notifications(
        hub_name=settings.notification_hub_name,
        connection_string=settings.notification_hub_connection_string,
    )

    await manager.start(redis)
    logger.info("Snapinator API started — environment: %s", settings.environment)

    yield

    await manager.stop()
    await cosmos_client.close_cosmos()
    await blob_client.close_blob()
    await redis_client.close_redis()
    logger.info("Snapinator API shut down")


def create_app() -> FastAPI:
    settings = get_settings()

    app = FastAPI(
        title="Snapinator API",
        version="0.1.0",
        lifespan=lifespan,
        docs_url=None if settings.is_production else "/docs",
        redoc_url=None if settings.is_production else "/redoc",
    )

    app.state.limiter = limiter
    app.add_exception_handler(RateLimitExceeded, _rate_limit_exceeded_handler)

    allowed_origins = [
        "https://snapinator.app",
        "https://www.snapinator.app",
    ]
    if not settings.is_production:
        allowed_origins += ["http://localhost:3000", "http://localhost:5173", "http://localhost:8080"]

    app.add_middleware(SecurityHeadersMiddleware)
    app.add_middleware(B2CAuthMiddleware)
    app.add_middleware(
        CORSMiddleware,
        allow_origins=allowed_origins,
        allow_credentials=True,
        allow_methods=["GET", "POST", "PATCH", "DELETE"],
        allow_headers=["Authorization", "Content-Type", "X-Request-ID"],
        max_age=600,
    )

    app.include_router(users.router)
    app.include_router(conversations.router)
    app.include_router(messages.router)
    app.include_router(snaps.router)
    app.include_router(notifications.router)
    app.include_router(ws.router)

    @app.get("/health", tags=["health"])
    async def health():
        return {"status": "ok"}

    return app


app = create_app()
