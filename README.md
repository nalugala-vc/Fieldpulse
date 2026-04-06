# FieldPulse

![FieldPulse app screens](frontend/assets/images/iPhone%2016.png)

A field-service management platform for managers and field technicians.
Managers create and assign jobs; technicians start jobs, complete checklists, capture photos and signatures — all with full offline support.

---

## Table of Contents

1. [Architecture Overview](#1-architecture-overview)
2. [Prerequisites](#2-prerequisites)
3. [Running the Project](#3-running-the-project)
   - [Option A — Docker (recommended, works on a fresh machine)](#option-a--docker-recommended)
   - [Option B — Local development (no Docker)](#option-b--local-development-no-docker)
4. [Physical-device setup (iOS / Android)](#4-physical-device-setup-ios--android)
5. [Demo accounts — how to sign in](#5-demo-accounts--how-to-sign-in)
6. [Running Tests](#6-running-tests)
7. [Seed data](#7-seed-data)
8. [Known Limitations & Incomplete Features](#8-known-limitations--incomplete-features)

---

## 1. Architecture Overview

| Layer | Technology |
|---|---|
| Mobile app | Flutter (Dart) · GetX · Drift (SQLite) · go_router |
| REST API | Django 6 · Django REST Framework · SimpleJWT |
| Real-time | Django Channels (WebSocket) · Redis channel layer |
| Background tasks | Celery · Redis broker |
| File storage | MinIO (S3-compatible) — checklist photos & signatures |
| Database | PostgreSQL 16 |
| Push notifications | Firebase Cloud Messaging (FCM) |

```
┌─────────────────────────────┐
│  Flutter app (iOS/Android)  │
│  • Offline-first (SQLite)   │
│  • Sync on reconnect        │
└────────────┬────────────────┘
             │ HTTPS / WSS
┌────────────▼────────────────┐     ┌──────────┐
│  Django API  :8000          │────▶│ Postgres │
│  + Channels WebSocket       │     └──────────┘
│  + Celery worker            │────▶│  Redis   │
└────────────┬────────────────┘     └──────────┘
             │ S3 API
      ┌──────▼──────┐
      │  MinIO :9000│  (photos, signatures)
      └─────────────┘
```

---

## 2. Prerequisites

### Docker path (Option A)
- [Docker Desktop](https://www.docker.com/products/docker-desktop/) ≥ 4.x (includes Compose V2)
- Flutter SDK ≥ 3.22 (`flutter --version`) for the mobile app

### Local path (Option B)
- Python 3.13
- PostgreSQL 16
- Redis 7
- MinIO (or an S3-compatible store)
- Flutter SDK ≥ 3.22

---

## 3. Running the Project

### Option A — Docker (recommended)

All backend services (API, Celery, PostgreSQL, Redis, MinIO) run in containers. No local database or Redis installation required.

#### 1. Clone and configure

```bash
git clone <repo-url>
cd fieldpulse/backend

# Copy the example env file
cp .env.example .env
```

Open `.env` and set at minimum:

```env
SECRET_KEY=replace-with-a-long-random-string

# Physical device media access (see section 4 if testing on a phone)
# PUBLIC_STORAGE_BASE_URL=http://<your-lan-ip>:9000
```

Everything else (DB host, Redis URL, MinIO endpoint) is already configured for Docker networking in `.env.example`.

#### 2. Start all services

```bash
# From the backend/ directory
docker compose up --build
```

This will:
- Start PostgreSQL, Redis, MinIO
- Create the MinIO bucket (`fieldpulse`)
- Run Django migrations automatically
- Start the API on **http://localhost:8000**
- Start the Celery worker

#### 3. Seed required data

In a second terminal (while the containers are running):

```bash
docker compose exec api python manage.py seed_roles
```

This creates the `Manager` and `Technician` permission groups that the app depends on.

#### 4. (Optional) Create a manager account

```bash
docker compose exec api python manage.py createsuperuser
# then open http://localhost:8000/admin and assign the user to the Manager group
```

Or register through the app's sign-up screen and set the group via the Django admin.

#### 5. MinIO console

Browse uploaded checklist photos and signatures at **http://localhost:9001**
(credentials: `minioadmin` / `minioadmin`).

---

### Option B — Local development (no Docker)

#### 1. Backend

```bash
cd fieldpulse/backend

# Create and activate a virtual environment
python3 -m venv venv
source venv/bin/activate        # Windows: venv\Scripts\activate

# Install dependencies
pip install -r requirements.txt

# Copy and edit env
cp .env.example .env
# Edit .env — set DB_HOST=localhost, REDIS_URL=redis://localhost:6379/0,
# MINIO_ENDPOINT=http://localhost:9000, SECRET_KEY=<random>

# Apply migrations
python manage.py migrate

# Seed roles
python manage.py seed_roles

# Start the dev server (supports WebSocket via Daphne/ASGI)
python manage.py runserver 0.0.0.0:8000
```

> **Note:** For WebSocket (real-time chat) to work you also need Redis running locally
> and to start Daphne instead of `runserver`:
> ```bash
> daphne -b 0.0.0.0 -p 8000 config.asgi:application
> ```

#### 2. Flutter app

```bash
cd fieldpulse/frontend

# Fetch packages
flutter pub get

# Run on a connected device or simulator
# Android emulator — API URL defaults to http://10.0.2.2:8000 (no dart-define needed)
flutter run

# iOS simulator
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000

# Release build for a physical device — see section 4
```

---

## 4. Physical-device setup (iOS / Android)

When running the app on a **real phone**, `localhost` / `127.0.0.1` refers to the device itself, not your Mac. Both the API and MinIO must be reachable via your machine's **LAN IP** (e.g. `192.168.x.x`).

### Step 1 — Find your Mac's LAN IP

```bash
ipconfig getifaddr en0    # macOS Wi-Fi
```

### Step 2 — Update `backend/.env`

```env
# Use the LAN IP so presigned MinIO URLs are reachable from the phone
MINIO_ENDPOINT=http://<lan-ip>:9000

# Optional but recommended — rewrites stored media URLs to the LAN IP
PUBLIC_STORAGE_BASE_URL=http://<lan-ip>:9000
```

Restart the Django server / Docker container after changing `.env`.

### Step 3 — Run the Flutter app with the LAN IP

```bash
flutter run --release \
  -d <device-id> \
  --dart-define=API_BASE_URL=http://<lan-ip>:8000
```

> `MEDIA_BASE_URL` does not need to be passed separately when `MINIO_ENDPOINT`
> and `PUBLIC_STORAGE_BASE_URL` are both set to the LAN IP on the server side.

### Step 4 — Firebase push notifications

Copy your `google-services.json` (Android) and `GoogleService-Info.plist` (iOS) into:
- `frontend/android/app/google-services.json`
- `frontend/ios/Runner/GoogleService-Info.plist`

Also place the Firebase Admin SDK JSON at `backend/firebase-service-account.json`
and set `FIREBASE_SERVICE_ACCOUNT_PATH=firebase-service-account.json` in `.env`.

---

## 5. Demo accounts — how to sign in

After running the seed commands (see [Seed data](#7-seed-data) below), two demo accounts are available:

| Role | Email | Password |
|---|---|---|
| **Manager** | `manager@fieldpulse.demo` | `Demo@1234` |
| **Technician** | `technician@fieldpulse.demo` | `Demo@1234` |

Open the Flutter app and sign in with either account.

- The **Manager** account can create jobs, assign technicians, view checklists, cancel jobs, and use the team chat.
- The **Technician** account (`Jordan Technician`) is pre-assigned to the three demo jobs created by `seed_phase3_checklists`. It can start jobs, complete checklists, upload photos/signatures, and work fully offline.

> **Forgot your password?** Re-run the seed with `--reset-password` to restore the defaults:
> ```bash
> python manage.py seed_roles --reset-password
> ```

---

## 6. Running Tests

### Flutter (unit + widget tests)

```bash
cd fieldpulse/frontend
flutter test
```

**93 tests** across the following suites:

| Suite | What it covers |
|---|---|
| `test/core/jobs/job_models_test.dart` | `JobSummary`, `JobDetail`, `ChecklistMediaRef` JSON parsing & getters |
| `test/core/jobs/cursor_pagination_test.dart` | `JobsPageResult` model; `TechnicianJobsController` infinite-scroll pagination (12 tests) |
| `test/core/offline/checklist_draft_test.dart` | `ChecklistDraft` serialisation, lifecycle getters, `copyWith` |
| `test/core/offline/job_cache_repository_test.dart` | `JobCacheRepository` — cache/retrieve jobs, draft queue, pending-start queue (in-memory Drift DB) |
| `test/core/offline/offline_sync_service_test.dart` | `OfflineSyncService` — sync flow, conflict detection, auto-sync on reconnect |
| `test/core/offline/widgets/sync_status_banner_test.dart` | `SyncStatusBanner` widget states (offline, pending, syncing) |
| `test/widget_test.dart` | App smoke test — verifies the widget tree builds without crashing |

### Django (backend)

The backend uses Django's built-in test runner. No dedicated test files have been written in this project yet; the API has been validated manually.

```bash
cd fieldpulse/backend
python manage.py test
```

---

## 7. Seed data

| Command | What it does |
|---|---|
| `python manage.py seed_roles` | Creates role groups and seeds demo manager (`manager@fieldpulse.demo`) and technician (`technician@fieldpulse.demo`) accounts — **required before first login** |
| `python manage.py seed_phase3_checklists` | Creates 3 checklist schemas and 3 demo jobs assigned to the demo technician |

Run them in order:

```bash
python manage.py seed_roles
python manage.py seed_phase3_checklists
```

---

## 8. Known Limitations & Incomplete Features

### Job cancellation not reflected in real time

When a **manager cancels a job**, the change is **not pushed to the technician's device** in real time. The technician's job list will still show the job as its previous status until they manually pull to refresh or restart the app.

**Workaround:** The technician can pull down to refresh the jobs list to get the latest status.

**Root cause:** Job status mutations (cancel, reassign) currently only write to the database; they do not emit a WebSocket event to the assigned technician's channel group. Adding a Channels `group_send` call in the cancel/reassign view would fix this.

---

### Push notifications unreliable on iOS simulator

FCM push notifications **do not reliably arrive on the iOS simulator** — this is a known Apple/Firebase limitation. APNs (Apple Push Notification service) requires a real device certificate and a physical device to deliver notifications end-to-end.

- **On a physical iPhone:** notifications work consistently every time.
- **On the iOS simulator:** notifications may be silently dropped or significantly delayed.

**Workaround:** Test push notification flows on a physical device.

---

### Temporary password for invited technicians

When a manager invites a technician, the account is created with the temporary password **`123456`**. There is currently no in-app prompt forcing the technician to change this password on first login.

**Workaround:** Technicians can change their password manually via Profile → Change Password.

---

### Offline job-start coordinates

When a technician starts a job while offline, the device coordinates at the time of the offline action are queued and replayed when connectivity is restored. If the device has moved significantly between going offline and reconnecting, the start coordinates recorded on the server may not reflect where the job was actually started.

---

### WebSocket / chat on Docker

The `api` container in `docker-compose.yml` uses **Gunicorn (WSGI)**, which does not support WebSockets. Real-time chat requires running with **Daphne (ASGI)**. In the Docker setup, chat message delivery falls back to polling; the WebSocket connection will not be established.

To enable WebSockets in Docker, replace the `api` command in `docker-compose.yml` with:
```yaml
command: >
  sh -c "python manage.py migrate --noinput &&
         daphne -b 0.0.0.0 -p 8000 config.asgi:application"
```
