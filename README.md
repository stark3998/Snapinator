# Snapinator

A Snapchat-inspired, end-to-end encrypted messaging app with native iOS (SwiftUI), a React web client, and a FastAPI backend on Azure. Users exchange permanent photo snaps and real-time text messages — the server never sees plaintext.

---

## Table of Contents

- [Overview](#overview)
- [Architecture](#architecture)
- [Security Model](#security-model)
- [Project Structure](#project-structure)
- [Prerequisites](#prerequisites)
- [Local Development](#local-development)
- [iOS App](#ios-app)
- [Web App](#web-app)
- [Backend API](#backend-api)
- [Infrastructure (Terraform)](#infrastructure-terraform)
- [CI/CD](#cicd)
- [Environment Variables](#environment-variables)
- [Verification Checklist](#verification-checklist)

---

## Overview

| Capability | Detail |
|---|---|
| Platforms | iOS 26+ (native SwiftUI), Web (React 18 + Vite 5) |
| Backend | FastAPI on Azure Container Apps |
| Auth | Azure AD B2C — email/password, Apple Sign-In, Google Sign-In |
| Encryption | P-256 Secure Enclave + AES-GCM 256-bit, true E2E |
| Messaging | WebSocket (real-time) + Redis pub/sub fan-out |
| Storage | Azure Blob Storage (encrypted bytes only) + Cosmos DB (metadata only) |
| Notifications | Azure Notification Hubs → APNs + Web Push |
| Snaps | Permanent (no auto-delete), stored encrypted in Blob |
| UI | iOS 26 Liquid Glass, MeshGradient, CoreHaptics, Dynamic Island |

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                          Client Layer                           │
│                                                                 │
│   iOS (SwiftUI)                    Web (React + MSAL)           │
│   ┌──────────────────┐             ┌──────────────────┐         │
│   │  CameraSession   │             │  MediaDevices    │         │
│   │  SnapCipher      │             │  SnapCipher.ts   │         │
│   │  MessageCipher   │             │  KeyStore.ts     │         │
│   │  KeyStore (SE)   │             │  (IndexedDB)     │         │
│   │  WebSocketMgr    │             │  WebSocketMgr.ts │         │
│   └──────────────────┘             └──────────────────┘         │
└─────────────────────┬───────────────────────┬───────────────────┘
                      │ HTTPS / WSS            │ HTTPS / WSS
                      ▼                        ▼
┌─────────────────────────────────────────────────────────────────┐
│                    Azure Container Apps                         │
│                    FastAPI (uvicorn, 1–10 replicas)             │
│                                                                 │
│   Routers: /users  /conversations  /messages  /snaps  /ws       │
│   Middleware: B2C JWT validation │ Security headers             │
│   WebSocket: ConnectionManager + Redis pub/sub bridge           │
└────────┬──────────────────────────────────────────┬────────────┘
         │ Managed Identity (no connection strings)  │
         ▼                                           ▼
┌────────────────────┐              ┌────────────────────────────┐
│   Azure Cosmos DB  │              │   Azure Blob Storage        │
│   (NoSQL API)      │              │   (encrypted bytes only,    │
│   users            │              │    write SAS 5 min,         │
│   conversations    │              │    read SAS 15 min)         │
│   messages         │              └────────────────────────────┘
└────────────────────┘
         │
         ▼
┌────────────────────┐  ┌─────────────┐  ┌──────────────────────┐
│  Azure Cache for   │  │ Azure Key   │  │  Azure Notification  │
│  Redis (pub/sub)   │  │ Vault       │  │  Hubs → APNs / Web   │
└────────────────────┘  └─────────────┘  └──────────────────────┘
```

### WebSocket Scaling

Each Container App replica runs `uvicorn workers=1`. Redis pub/sub channels (`conv:{conversation_id}`) bridge messages across replicas — every replica subscribes and delivers to its locally-held connections. KEDA scales on HTTP concurrency (100 req threshold, 1–10 replicas).

---

## Security Model

### True End-to-End Encryption

The server stores **only**: blob URL, encrypted AES key, ephemeral public key, and IV. It never receives or processes plaintext content.

### Key Hierarchy

| Key | Type | Storage | Notes |
|---|---|---|---|
| Identity private key | P-256 | **Secure Enclave** (iOS) / IndexedDB non-extractable (Web) | Hardware-bound on iOS, never exportable |
| Identity public key | P-256 | Keychain + server `/users/keys` | Safe to share |
| Ephemeral session key | P-256 CryptoKit | In-memory only | Discarded after ECDH |
| Conversation AES key | AES-256-GCM | Keychain (iOS) / IndexedDB (Web) | Per-conversation, rotated every 100 messages or 7 days |
| Database key | AES-256 | Keychain | Unlocks SQLCipher local DB |

> **Why P-256, not X25519**: Apple Secure Enclave does not support X25519. P-256 (`kSecAttrKeyTypeECSECPrimeRandom`) is the only ECDH curve supported natively by the SE. The ECDH operation executes inside the enclave via `SecKeyCopyKeyExchangeResult` — the private key never leaves hardware.

### Snap Encryption Flow

```
Alice (sender)                          Server                Bob (recipient)
     │                                     │                       │
     │  1. GET /users/{bob_id}/keys         │                       │
     │─────────────────────────────────────▶│                       │
     │◀─────────────────────────────────────│                       │
     │  (Bob's P-256 public key)            │                       │
     │                                     │                       │
     │  2. Generate ephemeral P-256 key (in-memory)                 │
     │  3. ECDH(ephemeral_priv, bob_pub) → shared_secret            │
     │  4. HKDF-SHA256 → 256-bit AES key                            │
     │  5. AES-GCM.seal(image_data)                                 │
     │                                     │                       │
     │  6. POST /snaps/upload-url          │                       │
     │─────────────────────────────────────▶│                       │
     │◀─────────────────────────────────────│                       │
     │  (write SAS URL, 5 min)              │                       │
     │                                     │                       │
     │  7. PUT ciphertext → Azure Blob ────────────────────────────▶(Blob)
     │     (FastAPI never sees this)        │                       │
     │                                     │                       │
     │  8. POST /snaps (metadata only)     │                       │
     │─────────────────────────────────────▶│                       │
     │                                     │  WS snap.new event    │
     │                                     │──────────────────────▶│
     │                                     │                       │
     │                                     │                       │  9. GET /snaps/{id}
     │                                     │◀──────────────────────│
     │                                     │  (SAS read URL)       │
     │                                     │──────────────────────▶│
     │                                     │                       │
     │                              (Blob) │◀──────────────────────│  10. Download ciphertext
     │                                     │                       │
     │                                     │          11. ECDH inside Secure Enclave
     │                                     │          12. AES-GCM.open → plaintext image
```

### Client-Side Content Safety

Because the server cannot scan E2E-encrypted content, safety checks run **before encryption**:
- **Images**: `VNCoreMLRequest` with bundled `NSFWClassifier.mlpackage` (Neural Engine)
- **Text**: `NLTagger` sentiment + keyword blocklist (`NaturalLanguage` framework)

Unsafe content is blocked before it is ever encrypted or uploaded.

### Push Notification Privacy

Notification payloads contain no message content — only a conversation ID and type:

```json
{
  "aps": { "alert": { "title": "New snap" }, "content-available": 1 },
  "conversation_id": "...",
  "type": "snap_received"
}
```

---

## Project Structure

```
Snapinator/
├── ios/                          # Native SwiftUI app
│   ├── Package.swift
│   └── Snapinator/
│       ├── App/                  # Entry point, AppDelegate, Configuration
│       ├── Core/
│       │   ├── Encryption/       # KeyStore, SnapCipher, MessageCipher
│       │   ├── Networking/       # NetworkClient (actor), WebSocketManager, JWTManager
│       │   ├── Persistence/      # GRDB + SQLCipher local DB
│       │   ├── PushNotifications/
│       │   ├── LiveActivities/   # Dynamic Island SnapDeliveryActivity
│       │   └── ContentSafety/
│       ├── Features/
│       │   ├── Auth/             # AuthStore (@Observable), B2CAuthProvider, Apple/Google
│       │   ├── Camera/           # CameraSession (actor), filters, haptics
│       │   ├── Conversations/    # List, thread, message bubbles
│       │   ├── Snaps/            # Preview, viewer
│       │   └── Profile/
│       └── DesignSystem/
│           ├── Animations/       # ParticleBurst, PolaroidReveal, TypingIndicator
│           ├── Components/       # SnapButton (primary, glass, ghost, destructive)
│           └── Theme/            # SnapColors, 8pt grid
│
├── web/                          # React 18 + Vite 5 + Tailwind web app
│   ├── src/
│   │   ├── auth/                 # MSAL B2C PKCE config
│   │   ├── crypto/               # KeyStore.ts, SnapCipher.ts (Web Crypto API)
│   │   ├── ws/                   # WebSocketManager.ts (singleton + backoff)
│   │   └── features/
│   │       ├── conversations/    # ConversationsPage, ConversationThread
│   │       ├── camera/
│   │       ├── snaps/
│   │       └── profile/
│   └── package.json
│
├── api/                          # FastAPI backend
│   ├── app/
│   │   ├── main.py               # App factory, lifespan, middleware, CORS
│   │   ├── config.py             # pydantic-settings from env/Key Vault
│   │   ├── core/
│   │   │   ├── b2c_validator.py  # JWKS cache + RS256 JWT validation
│   │   │   ├── blob_client.py    # SAS generation (write 5min / read 15min)
│   │   │   ├── cosmos_client.py  # Managed identity CosmosAsyncClient
│   │   │   ├── redis_client.py   # Async Redis pool
│   │   │   └── notification_client.py
│   │   ├── repositories/         # BaseRepository[T] + User/Conversation/Message
│   │   ├── routers/              # users, conversations, messages, snaps, ws
│   │   ├── models/               # Pydantic v2 schemas
│   │   ├── middleware/           # Auth + security headers
│   │   └── ws/                   # ConnectionManager + Redis pub/sub bridge
│   ├── Dockerfile
│   ├── pyproject.toml
│   └── tests/
│
├── infra/                        # Terraform (Azure)
│   ├── main.tf
│   ├── modules/
│   │   ├── container_apps/
│   │   ├── container_registry/
│   │   ├── cosmos_db/
│   │   ├── blob_storage/
│   │   ├── redis/
│   │   ├── key_vault/
│   │   └── notification_hubs/
│   └── environments/
│       ├── dev.tfvars
│       └── prod.tfvars
│
├── .github/workflows/
│   ├── ci.yml                    # ruff + mypy + pytest + xcodebuild + web lint
│   └── cd.yml                    # OIDC → ACR build/push → Container App update
│
└── docker-compose.dev.yml        # Local: FastAPI + Redis + Cosmos emulator + Azurite
```

---

## Prerequisites

### Common
- [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) ≥ 2.60
- [Terraform](https://developer.hashicorp.com/terraform/install) ≥ 1.8
- [Docker Desktop](https://www.docker.com/products/docker-desktop/)
- An Azure subscription with Contributor access

### iOS
- macOS 15 (Sequoia) or later
- Xcode 26 beta or later
- Apple Developer account (for device builds and APNs)
- iPhone 16 for Camera Control testing (simulator works for everything else)

### Backend
- Python 3.12+
- [uv](https://github.com/astral-sh/uv) (recommended) or pip

### Web
- Node.js 20+ / npm 10+

---

## Local Development

### 1. Start the local stack

```bash
docker-compose -f docker-compose.dev.yml up -d
```

This starts:
- **FastAPI** on `http://localhost:8000`
- **Redis** on `localhost:6379`
- **Cosmos DB Emulator** on `https://localhost:8081`
- **Azurite** (Blob Storage emulator) on `http://localhost:10000`

### 2. Install Python dependencies

```bash
cd api
uv venv && source .venv/bin/activate   # Windows: .venv\Scripts\activate
uv pip install -r requirements.txt -r requirements-dev.txt
```

### 3. Configure local environment

Copy the example env file and fill in local values:

```bash
cp api/.env.example api/.env
```

Key values for local dev (all others can stay as defaults):

```
LOCAL_MODE=true          # skips B2C JWT validation, returns mock user
COSMOS_ENDPOINT=https://localhost:8081
COSMOS_KEY=C2y6yDjf5/R+ob0N8A7Cgv30VRDJIWEHLM+4QDU5DE2nQ9nDuVTqobD4b4RRSebUVf81xKXQdtouZa9GE4NXw==
BLOB_ACCOUNT_URL=http://localhost:10000/devstoreaccount1
BLOB_ACCOUNT_KEY=Eby8vdM02xNOcqFlqUwJPLlmEtlCDXJ1OUzFT50uSRZ6IFsuFq2UVErCz4I6tiqQY+Bk4CYJ=
REDIS_URL=redis://localhost:6379
```

### 4. Run the API

```bash
cd api
uvicorn app.main:app --reload --port 8000
```

Health check: `curl http://localhost:8000/health`

### 5. Run tests

```bash
cd api
pytest -v
```

---

## iOS App

### Setup

1. Open `ios/` in Xcode (it uses Swift Package Manager — no `xcworkspace` required).
2. Select the `Snapinator` scheme and your target device.
3. Create `ios/Snapinator/App/Snapinator.xcconfig` (gitignored):

```xcconfig
API_BASE_URL = http://localhost:8000
WS_BASE_URL = ws://localhost:8000
B2C_TENANT_NAME = snapinatorb2c
B2C_CLIENT_ID = <your-b2c-app-client-id>
B2C_USER_FLOW = B2C_1_signupsignin
NOTIFICATION_HUB_NAME = <your-hub>
NOTIFICATION_HUB_CONNECTION = <your-listen-connection-string>
```

4. Set `LOCAL_MODE=true` in the API while doing iOS dev — this bypasses B2C and returns a mock user so you can iterate without a full auth setup.

### Key iOS files

| File | Purpose |
|---|---|
| [App/SnapinatorApp.swift](ios/Snapinator/App/SnapinatorApp.swift) | `@main`, injects `AuthStore`, `WebSocketManager`, `NotificationHandler` into environment |
| [Core/Encryption/KeyStore.swift](ios/Snapinator/Core/Encryption/KeyStore.swift) | Secure Enclave P-256 key generation and ECDH |
| [Core/Encryption/SnapCipher.swift](ios/Snapinator/Core/Encryption/SnapCipher.swift) | Snap encrypt/decrypt (ephemeral ECDH + AES-GCM) |
| [Core/Encryption/MessageCipher.swift](ios/Snapinator/Core/Encryption/MessageCipher.swift) | Text message encrypt/decrypt (session key + rotation) |
| [Core/Networking/WebSocketManager.swift](ios/Snapinator/Core/Networking/WebSocketManager.swift) | Actor — reconnect, backoff, snap prefetch channel |
| [Features/Camera/Camera/CameraSession.swift](ios/Snapinator/Features/Camera/Camera/CameraSession.swift) | Actor wrapping `AVCaptureSession` |
| [Features/Camera/Filters/VisionFilterProcessor.swift](ios/Snapinator/Features/Camera/Filters/VisionFilterProcessor.swift) | Metal-backed CIFilter pipeline (singleton `CIContext`) |
| [Features/Camera/Haptics/HapticEngine.swift](ios/Snapinator/Features/Camera/Haptics/HapticEngine.swift) | Pre-compiled `CHHapticPatternPlayer` instances |
| [Core/LiveActivities/SnapDeliveryActivity.swift](ios/Snapinator/Core/LiveActivities/SnapDeliveryActivity.swift) | Dynamic Island snap delivery progress |

### Dynamic Island setup

`SnapDeliveryActivity.swift` contains the `ActivityAttributes` and `ActivityManager` code. To enable the Dynamic Island UI:

1. Add a **Widget Extension** target in Xcode (`File → New → Target → Widget Extension`)
2. Name it `SnapinatorWidgetExtension`
3. Add `NSSupportsLiveActivities = YES` to the main app's `Info.plist`
4. Uncomment the widget view code in `SnapDeliveryActivity.swift`

### iOS 26 features

| Feature | Where |
|---|---|
| Liquid Glass (`.ultraThinMaterial` + `.glassEffect`) | Input bar, camera controls, message bubbles, auth buttons |
| Floating tab bar (`.tabBarMinimizeBehavior(.onScrollDown)`) | `ConversationsListView` |
| `NavigationTransition.zoom` | Conversation list → thread |
| `MeshGradient` animated background | `SplashView`, `AuthFlowView` |
| `@Observable` macro | All view models — replaces `ObservableObject + @Published` |
| CoreHaptics patterns | Shutter, snap-received, message-sent, filter-tick |
| Particle burst (`Canvas + TimelineView`) | Send button in `ConversationThreadView` |
| Polaroid reveal modifier | Snap thumbnails in `MessageBubbleView` |

---

## Web App

### Setup

```bash
cd web
npm install
cp .env.example .env.local
```

`.env.local` minimum:

```
VITE_API_BASE_URL=http://localhost:8000
VITE_WS_BASE_URL=ws://localhost:8000
VITE_B2C_CLIENT_ID=<your-b2c-client-id>
VITE_B2C_TENANT_NAME=snapinatorb2c
VITE_B2C_USER_FLOW=B2C_1_signupsignin
```

### Run

```bash
npm run dev      # http://localhost:5173
npm run build    # production build → dist/
npm run test     # Vitest
```

### Key web files

| File | Purpose |
|---|---|
| [web/src/auth/msalConfig.ts](web/src/auth/msalConfig.ts) | MSAL B2C PKCE config |
| [web/src/crypto/KeyStore.ts](web/src/crypto/KeyStore.ts) | IndexedDB non-extractable P-256 key management |
| [web/src/crypto/SnapCipher.ts](web/src/crypto/SnapCipher.ts) | Web Crypto ECDH + HKDF-SHA256 + AES-GCM (mirrors iOS exactly) |
| [web/src/ws/WebSocketManager.ts](web/src/ws/WebSocketManager.ts) | Singleton, exponential backoff reconnect |
| [web/src/features/conversations/ConversationThread.tsx](web/src/features/conversations/ConversationThread.tsx) | Real-time thread with optimistic UI |

---

## Backend API

### API Routes

| Method | Path | Auth | Purpose |
|---|---|---|---|
| `GET` | `/health` | Public | Health check |
| `GET` | `/users/me` | JWT | Current user profile |
| `PATCH` | `/users/me` | JWT | Update display name |
| `GET` | `/users/{id}/keys` | JWT | Fetch recipient's public key bundle |
| `POST` | `/conversations` | JWT | Create or find conversation |
| `GET` | `/conversations` | JWT | List conversations |
| `POST` | `/messages` | JWT | Send encrypted text message |
| `GET` | `/messages` | JWT | Paginate messages in conversation |
| `POST` | `/snaps/upload-url` | JWT | Issue write SAS (5 min) |
| `POST` | `/snaps` | JWT | Persist snap metadata after blob upload |
| `GET` | `/snaps/{id}` | JWT | Get snap with read SAS (15 min) |
| `POST` | `/notifications/register` | JWT | Register APNs / Web Push device token |
| `WS` | `/ws?token=...` | JWT (query) | Real-time event stream |

### WebSocket Event Protocol

**Server → Client:**

```json
{ "type": "snap.new",    "payload": { "conversation_id", "message_id", "sender_id", "sent_at" } }
{ "type": "message.new", "payload": { "conversation_id", "message_id", "ciphertext_b64", "encrypted_aes_key_recipient", "sender_ephemeral_pub", "iv_b64" } }
{ "type": "user.typing", "payload": { "conversation_id", "user_id" } }
{ "type": "user.online", "payload": { "user_id" } }
```

**Client → Server:**

```json
{ "type": "typing.start", "payload": { "conversation_id" } }
{ "type": "ack",          "payload": { "received_message_id" } }
```

### Rate Limits (slowapi + Redis)

| Endpoint class | Limit |
|---|---|
| Auth endpoints | 5 req/min per IP |
| Read endpoints | 60 req/min per user |
| `/snaps/upload-url` | 30 req/min per user |
| `/notifications/register` | 10 req/hour per user |

---

## Infrastructure (Terraform)

### First-time setup

```bash
cd infra
az login
az account set --subscription "<your-subscription-id>"

terraform init
terraform plan -var-file="environments/dev.tfvars"
terraform apply -var-file="environments/dev.tfvars"
```

### What gets created

| Resource | SKU (dev) | SKU (prod) |
|---|---|---|
| Azure Container Registry | Basic | Standard |
| Azure Container Apps Environment | — | — |
| Container App (FastAPI) | 0.5 vCPU / 1 GB, 1–10 replicas | 1 vCPU / 2 GB |
| Azure Cosmos DB | Serverless | Autoscale 4000 RU/s |
| Azure Blob Storage | LRS | ZRS |
| Azure Cache for Redis | Basic C1 | Standard C1 |
| Azure Key Vault | Standard | Standard, purge protection |
| Azure Notification Hubs | Free | Standard |

All Azure-to-Azure calls use **managed identity** — no connection strings in application code. Container App environment variables reference Key Vault secrets via `secretRef`.

### Cosmos DB containers

| Container | Partition Key | Notes |
|---|---|---|
| `users` | `/id` | Stores `public_key_p256` (base64); unique index on `email` |
| `conversations` | `/id` | Unique index on `participant_key` (`"uid_a#uid_b"` sorted) |
| `messages` | `/conversation_id` | Encrypted fields excluded from indexing |

---

## CI/CD

### CI (`ci.yml`) — runs on every PR

1. **Python**: `ruff` lint → `mypy` type check → `pytest` (fakeredis + mock Cosmos)
2. **iOS**: `xcodebuild test -scheme Snapinator` on macOS runner
3. **Web**: `npm run lint` → `npm run test` → `npm run build`

### CD (`cd.yml`) — runs on merge to `main`

1. OIDC passwordless login to Azure (`id-token: write`, no stored secrets)
2. `docker build` → push to Azure Container Registry
3. `az containerapp update` → new image deployed
4. Health poll until `/health` returns 200
5. Separate job deploys web to Azure Static Web Apps

### Required GitHub Secrets / Variables

| Name | Where | Value |
|---|---|---|
| `AZURE_CLIENT_ID` | Secret | Federated credential client ID |
| `AZURE_TENANT_ID` | Secret | Azure tenant ID |
| `AZURE_SUBSCRIPTION_ID` | Secret | Azure subscription ID |
| `ACR_LOGIN_SERVER` | Variable | e.g. `snapinator.azurecr.io` |
| `CONTAINER_APP_NAME` | Variable | Container App name |
| `RESOURCE_GROUP` | Variable | Resource group name |
| `AZURE_STATIC_WEB_APPS_TOKEN` | Secret | SWA deployment token |

---

## Environment Variables

The FastAPI app reads all config via `pydantic-settings`. In production, secrets are injected from Key Vault via Container App `secretRef` — never set directly.

| Variable | Source | Purpose |
|---|---|---|
| `LOCAL_MODE` | env | `true` → skip B2C auth, return mock user. **Never set in staging/prod.** |
| `B2C_TENANT_NAME` | env | Azure AD B2C tenant name |
| `B2C_CLIENT_ID` | env | B2C app (client) ID |
| `B2C_USER_FLOW` | env | e.g. `B2C_1_signupsignin` |
| `COSMOS_ENDPOINT` | env | Cosmos DB endpoint URL |
| `BLOB_ACCOUNT_URL` | env | Blob Storage endpoint |
| `REDIS_URL` | env | Redis connection URL |
| `NOTIFICATION_HUB_CONNECTION` | **Key Vault** | Notification Hubs listen connection string |
| `NOTIFICATION_HUB_NAME` | env | Notification hub name |
| `ALLOWED_ORIGINS` | env | Comma-separated CORS origins |

---

## Verification Checklist

End-to-end test scenarios to run before shipping:

- [ ] Sign up with email, Apple, and Google — all produce a valid B2C JWT FastAPI accepts
- [ ] Alice generates P-256 key pair → public key stored on server; Bob does the same
- [ ] Alice snaps a photo → on-device safety check passes → encrypted → SAS upload → metadata POST → Bob receives WebSocket `snap.new`
- [ ] Bob decrypts snap — plaintext never leaves device — image displayed with polaroid reveal animation
- [ ] Kill WebSocket on Bob's side → push notification delivered via APNs with no content in payload
- [ ] Send text message — E2E encrypted, appears instantly via WebSocket with spring animation
- [ ] Set per-conversation background image — persists across app restarts (GRDB)
- [ ] Camera Control button (iPhone 16 hardware) triggers capture
- [ ] Real-time filter preview at 60 fps without frame drops (profile with Instruments → GPU)
- [ ] Dynamic Island shows snap delivery progress (encrypting → uploading → delivered)
- [ ] Floating glass tab bar retreats on scroll, returns on scroll up
- [ ] `docker-compose up` → full local stack functional (Cosmos emulator + Azurite + Redis)
- [ ] 2 Container App replicas running simultaneously — messages fan-out correctly via Redis pub/sub
- [ ] Snap prefetch: WS `snap.new` triggers background download before user taps conversation

---

## License

Private repository — all rights reserved.
