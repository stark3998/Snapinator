"""Azure AD B2C JWT validation — JWKS-backed, RS256 only."""

import asyncio
import logging
from datetime import UTC, datetime, timedelta

import httpx
from jose import JWTError, jwk, jwt
from jose.utils import base64url_decode

logger = logging.getLogger(__name__)

_jwks_cache: dict = {}
_jwks_fetched_at: datetime | None = None
_JWKS_TTL = timedelta(hours=1)
_discovery_url: str = ""
_jwks_uri: str = ""
_client_id: str = ""
_user_flow: str = ""


async def initialize(discovery_url: str, client_id: str, user_flow: str) -> None:
    global _discovery_url, _client_id, _user_flow
    _discovery_url = discovery_url
    _client_id = client_id
    _user_flow = user_flow
    await _refresh_jwks()


async def _refresh_jwks() -> None:
    global _jwks_cache, _jwks_fetched_at, _jwks_uri
    async with httpx.AsyncClient(timeout=10) as client:
        disc = await client.get(_discovery_url)
        disc.raise_for_status()
        meta = disc.json()
        _jwks_uri = meta["jwks_uri"]

        jwks_resp = await client.get(_jwks_uri)
        jwks_resp.raise_for_status()
        _jwks_cache = {k["kid"]: k for k in jwks_resp.json()["keys"]}
        _jwks_fetched_at = datetime.now(UTC)
        logger.info("JWKS refreshed, %d keys loaded", len(_jwks_cache))


async def refresh_jwks_periodically(interval: int = 3600) -> None:
    while True:
        await asyncio.sleep(interval)
        try:
            await _refresh_jwks()
        except Exception:
            logger.exception("JWKS refresh failed — using cached keys")


def _get_jwk(kid: str) -> dict:
    now = datetime.now(UTC)
    if _jwks_fetched_at and (now - _jwks_fetched_at) > _JWKS_TTL:
        # stale — caller should trigger async refresh, use cached for now
        logger.warning("JWKS cache stale — using cached keys until next refresh")
    if kid not in _jwks_cache:
        raise JWTError(f"Unknown kid: {kid}")
    return _jwks_cache[kid]


async def validate_token(token: str) -> dict:
    """Validate a B2C access token. Returns claims dict on success, raises JWTError on failure."""
    try:
        unverified_header = jwt.get_unverified_header(token)
    except JWTError as e:
        raise JWTError(f"Invalid token header: {e}") from e

    if unverified_header.get("alg") != "RS256":
        raise JWTError("Only RS256 tokens are accepted")

    kid = unverified_header.get("kid", "")
    jwk_data = _get_jwk(kid)

    public_key = jwk.construct(jwk_data)
    message, encoded_sig = token.rsplit(".", 1)
    decoded_sig = base64url_decode(encoded_sig.encode())
    if not public_key.verify(message.encode(), decoded_sig):
        raise JWTError("Signature verification failed")

    claims = jwt.get_unverified_claims(token)

    now = datetime.now(UTC).timestamp()
    if claims.get("exp", 0) < now:
        raise JWTError("Token expired")
    if claims.get("nbf", now) > now + 30:
        raise JWTError("Token not yet valid")

    if claims.get("aud") != _client_id:
        raise JWTError("Invalid audience")

    tfp = claims.get("tfp") or claims.get("acr", "")
    if tfp.lower() != _user_flow.lower():
        raise JWTError(f"Unexpected user flow: {tfp}")

    if "oid" not in claims:
        raise JWTError("Missing oid claim")

    return claims
