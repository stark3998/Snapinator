"""Azure Notification Hubs — push dispatch for APNs and Web Push."""

import json
import logging

import httpx

logger = logging.getLogger(__name__)

_hub_name: str = ""
_connection_string: str = ""


def init_notifications(hub_name: str, connection_string: str) -> None:
    global _hub_name, _connection_string
    _hub_name = hub_name
    _connection_string = connection_string


async def send_to_user(user_id: str, conversation_id: str, sender_id: str) -> None:
    """Send a privacy-preserving push notification — no message content in payload."""
    if not _hub_name or not _connection_string:
        logger.debug("Notification Hubs not configured — skipping push")
        return

    apns_payload = {
        "aps": {
            "alert": {"title": "Snapinator", "body": "You have a new message"},
            "sound": "default",
            "badge": 1,
            "content-available": 1,
        },
        "snapinator": {
            "conversation_id": conversation_id,
            "sender_id": sender_id,
        },
    }

    web_push_payload = {
        "title": "Snapinator",
        "body": "You have a new message",
        "data": {
            "conversation_id": conversation_id,
            "sender_id": sender_id,
        },
    }

    tag = f"user:{user_id}"

    try:
        await _send_notification(tag, apns_payload, platform="apple")
        await _send_notification(tag, web_push_payload, platform="browser")
    except Exception:
        logger.exception("Push notification failed for user %s", user_id)


async def _send_notification(tag: str, payload: dict, platform: str) -> None:
    """Send via Notification Hubs REST API."""
    # Parse connection string for endpoint and SAS key
    parts = dict(kv.split("=", 1) for kv in _connection_string.split(";") if "=" in kv)
    endpoint = parts.get("Endpoint", "").rstrip("/")
    if not endpoint:
        return

    url = f"{endpoint}/{_hub_name}/messages/?api-version=2015-01"
    headers = {
        "Content-Type": "application/json",
        "ServiceBusNotification-Tags": tag,
        "ServiceBusNotification-Format": platform,
        "Authorization": _build_sas_token(endpoint),
    }

    async with httpx.AsyncClient(timeout=10) as client:
        resp = await client.post(url, headers=headers, content=json.dumps(payload))
        if resp.status_code not in (200, 201):
            logger.warning("Notification Hubs returned %d for tag %s", resp.status_code, tag)


def _build_sas_token(resource_uri: str) -> str:
    import base64
    import hashlib
    import hmac
    import time
    import urllib.parse

    parts = dict(kv.split("=", 1) for kv in _connection_string.split(";") if "=" in kv)
    key_name = parts.get("SharedAccessKeyName", "")
    key = parts.get("SharedAccessKey", "")

    expiry = int(time.time()) + 3600
    string_to_sign = urllib.parse.quote_plus(resource_uri) + "\n" + str(expiry)
    sig = base64.b64encode(
        hmac.new(key.encode(), string_to_sign.encode(), hashlib.sha256).digest()
    ).decode()
    return (
        f"SharedAccessSignature sr={urllib.parse.quote_plus(resource_uri)}"
        f"&sig={urllib.parse.quote_plus(sig)}&se={expiry}&skn={key_name}"
    )
