import json
import logging

from fastapi import APIRouter, WebSocket, WebSocketDisconnect

from app.core import b2c_validator
from app.ws.connection_manager import manager
from app.ws.event_handlers import handle_client_event

logger = logging.getLogger(__name__)
router = APIRouter(tags=["websocket"])


@router.websocket("/ws")
async def websocket_endpoint(websocket: WebSocket, token: str = ""):
    # Authenticate before accepting
    try:
        claims = await b2c_validator.validate_token(token)
        user_id: str = claims["oid"]
    except Exception:
        await websocket.close(code=4001)
        return

    await manager.connect(user_id, websocket)
    try:
        await websocket.send_json({"type": "connection.ack", "user_id": user_id})
        while True:
            raw = await websocket.receive_text()
            try:
                event = json.loads(raw)
                await handle_client_event(user_id, event)
            except json.JSONDecodeError:
                logger.debug("Non-JSON message from %s: %s", user_id, raw[:100])
    except WebSocketDisconnect:
        pass
    finally:
        await manager.disconnect(user_id)
