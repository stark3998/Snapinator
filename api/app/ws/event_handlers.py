"""Route incoming WebSocket client events to service calls."""

import logging

from .connection_manager import manager

logger = logging.getLogger(__name__)


async def handle_client_event(user_id: str, event: dict) -> None:
    event_type = event.get("type")
    payload = event.get("payload", {})

    match event_type:
        case "typing.start":
            await manager.publish_to_conversation(
                payload.get("conversation_id", ""),
                {
                    "type": "user.typing",
                    "payload": {
                        "conversation_id": payload.get("conversation_id"),
                        "user_id": user_id,
                    },
                },
            )
        case "typing.stop":
            await manager.publish_to_conversation(
                payload.get("conversation_id", ""),
                {
                    "type": "user.stopped_typing",
                    "payload": {
                        "conversation_id": payload.get("conversation_id"),
                        "user_id": user_id,
                    },
                },
            )
        case "ack":
            # delivery acknowledgement — could update message status in DB
            pass
        case _:
            logger.debug("Unknown WS event type '%s' from user %s", event_type, user_id)
