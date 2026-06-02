"""B2C JWT auth middleware — validates every request except excluded paths."""

from jose import JWTError
from starlette.middleware.base import BaseHTTPMiddleware
from starlette.requests import Request
from starlette.responses import JSONResponse

from app.core import b2c_validator

EXCLUDED_PATHS = {"/health", "/docs", "/openapi.json", "/redoc", "/ws"}


class B2CAuthMiddleware(BaseHTTPMiddleware):
    async def dispatch(self, request: Request, call_next):
        if request.url.path in EXCLUDED_PATHS or request.url.path.startswith("/ws"):
            return await call_next(request)

        auth_header = request.headers.get("Authorization", "")
        if not auth_header.startswith("Bearer "):
            return JSONResponse({"detail": "Missing Bearer token"}, status_code=401)

        token = auth_header[7:]
        try:
            claims = await b2c_validator.validate_token(token)
        except JWTError as e:
            return JSONResponse({"detail": str(e)}, status_code=401)

        request.state.user_id = claims["oid"]
        request.state.claims = claims
        return await call_next(request)
