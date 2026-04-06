# FieldPulse — Architectural Decisions

![FieldPulse in action](frontend/assets/images/Hand%20and%20iPhone%2016%20Pro.png)

This document records the significant design choices made during development, the trade-offs considered, and what would be done differently with more time.

---

## 1. State management approach

### Decision: GetX for UI state, `ValueNotifier` for cross-widget reactive state

**What we chose:**

- **GetX (`GetxController` + `GetBuilder`)** for per-screen/per-feature MVVM controllers (`TechnicianJobsController`, `TechnicianChatsController`, etc.). Each screen has one controller that owns loading state, data lists, and user interaction logic.
- **`ValueNotifier<T>`** for the three shared sync observables in `OfflineSyncService` (`isOnline`, `isSyncing`, `pendingCount`). These are read by multiple widgets across different screens and needed to survive widget rebuilds.
- **`fpdart`'s `Either<AppFailure, T>`** as the return type for every repository call, avoiding `try/catch` scattered across controllers and making the success/failure branches explicit at the call site.

**Why GetX and not Riverpod / BLoC / Provider:**

GetX was chosen for its low ceremony and fast development cycle given the 72hr time limit. Compared to BLoC (which requires an event class, a state class, and a bloc class per feature) or Riverpod (which requires provider declarations, `ref` threading through widget trees, and a `ProviderScope` at the root), GetX lets you write a single `GetxController` subclass, call `Get.put(MyController())` once, and read it anywhere with `Get.find<MyController>()` — no `BuildContext` required. For a field-service app with many distinct screens, tight deadlines, and a clear MVVM-per-screen structure, that simplicity was the right trade-off.

Other concrete wins:
- `GetBuilder` rebuilds only the widgets that call `update()`, not the whole subtree.
- `Get.find<T>()` gives controllers imperative access to sibling services (e.g. a navigation handler calling `syncService.syncNow()`) without prop-drilling or `ref.read`.
- Controller lifecycle (`onInit`, `onReady`, `onClose`) is co-located with the controller, not scattered across `initState`/`dispose` in widgets.

The one genuine downside is testability — GetX's global registry means controllers must be instantiated manually in tests (without `Get.put`), and `update()` is a no-op with no `GetBuilder` listening. The test suite works around this by asserting directly on controller fields (`controller.visibleJobs`, `controller.hasMore`) rather than counting widget rebuilds.

**Why `ValueNotifier` for sync state instead of `RxBool`:**

The sync banner (`SyncStatusBanner`) is outside the GetX controller tree — it lives in the shell `TechnicianMainNavigation`, not inside any `GetBuilder`. `ValueNotifier` + `ListenableBuilder` integrates cleanly with Flutter's native widget system and doesn't require `OfflineSyncService` to be a `GetxController`. It also makes `OfflineSyncService` testable as a plain Dart class with no GetX dependency.

---

## 2. Offline sync and conflict resolution

### Decision: Three-table SQLite schema with a coordinator service

**Schema:**

| Table | Purpose |
|---|---|
| `local_kv` | Generic key-value JSON store — caches job lists, job details, and checklist drafts under typed composite keys |
| `sync_queue` | Row per media file (photo / signature) waiting to upload, with retry count and status |

Both tables live in a single Drift `AppDatabase`. There is no separate "offline database"; the same SQLite file holds both cache and queue data.

**Why a generic `local_kv` table instead of typed tables for each entity:**

Typed tables require a code-generation cycle (`drift_dev build_runner`) for every new cached entity. A `local_kv(key TEXT, value TEXT)` table lets the app cache any JSON blob under a namespaced key (`cache:job_list:7:...`, `cache:job_detail:42`, `draft:checklist:42`) without schema migrations. The trade-off is no compile-time column safety and no indexed queries on JSON fields, but job counts per technician are small enough (< 100 visible jobs at a time) that a full-table scan of `local_kv` is imperceptible.

**Why a separate `sync_queue` table for media:**

Media uploads (photos, signatures) have fundamentally different retry semantics from checklist text data. A photo is a file on disk; the queue row only stores the file path. Failures need per-item retry counts, exponential back-off awareness, and permanent failure marking (after 4 attempts, `retry_count = 4` excludes the row from `getPendingItems()`). Mixing this into `local_kv` would have required encoding retry state in JSON blobs.

**Coordinator: `OfflineSyncService`**

One service owns the full sync lifecycle: connectivity subscription, pending-count computation, sync ordering, and conflict emission. The ordering is deliberate:

```
syncNow()
  1. _syncPendingJobStarts   — replay queued location-stamped "start job" calls
  2. _syncPendingChecklists  — push checklist drafts (draft or submitted)
  3. SyncQueueWorker.processQueue — upload photos / signatures
```

Step 1 before step 2 ensures the job is `in_progress` on the server before a checklist submission arrives. Step 2 before step 3 ensures the checklist response row exists before media is associated with it.

### Conflict resolution

**Decision: Last-write-wins with an opt-in manual merge UI**

When `_syncPendingChecklists` runs, it fetches the authoritative `JobDetail` from the server and compares `serverDetail.checklistResponse.updatedAt` against the timestamp stored in the local draft (`draft.serverUpdatedAt` — the server timestamp at the time the draft was last fetched).

```
if serverUpdatedAt > draft.serverUpdatedAt → conflict
```

On conflict the draft is marked `status: conflict` in `local_kv` and a job ID is emitted on `conflictStream`. `TechnicianMainNavigation` listens and presents `ConflictResolutionSheet` where the technician can choose to keep their local version, accept the server version, or view both side by side for text fields.

**Trade-off:** The conflict check requires a round-trip `GET /jobs/{id}/` for every queued draft. For a technician with 5 queued drafts, that is 5 extra requests on reconnect. With more time, the server could return a `server_version` scalar on the checklist response that the client could cache and compare locally, removing the need for the full `GET`.

---

## 3. Significant architectural decisions and trade-offs

### 3.1 Cursor-based pagination — backend always on, frontend hybrid

**Backend:** `JobCursorPagination` (ordered by `('-scheduled_start', '-id')`, page size 20) is applied to every job list endpoint. The `id` tiebreaker makes cursor positions stable even when multiple jobs share the same `scheduled_start`.

**Frontend (day view):** `listJobsForLocalCalendarDay` follows the DRF `next` link in a `while` loop and fetches all pages eagerly. A technician's daily workload realistically fits in one page (≤ 20 jobs), so this is equivalent to a single request in practice.

**Frontend (range/month/year views):** `TechnicianJobsController.reloadJobList` calls `listJobsPage` for the first page only and stores `nextCursor`. `ScrollController` fires `loadMore()` when the user scrolls within 300 px of the bottom, appending the next page. `RepaintBoundary` wraps each `JobListCard` so scrolling through 500+ loaded cards does not cascade repaints.

**Trade-off:** The day-view eager-fetch means a technician with an unusually large daily load (> 100 jobs) will wait for all pages to load before seeing any. The correct fix is to unify both paths to use `listJobsPage`, but since that would change the timeline widget's data source (which requires the full day's jobs to render the time axis), it was deferred.

### 3.2 Media URL resolution — two-layer rewrite

Checklist photos and signatures are stored in MinIO. The URL a server returns embeds the MinIO endpoint host. On a physical device, `localhost:9000` is the device itself, not the development machine.

Two complementary mechanisms handle this:

1. **Server-side (`PUBLIC_STORAGE_BASE_URL`):** `client_facing_media_url()` replaces the URL's scheme/host/port with the configured base before returning it in API responses. Setting `MINIO_ENDPOINT` to the LAN IP also ensures presigned URL signatures are computed with the correct host.
2. **Client-side (`MediaUrl.resolve()`):** If `MEDIA_BASE_URL` is passed at build time, it overrides the URL's origin. Otherwise, known "bad" hosts (`localhost`, `127.0.0.1`, `minio`) are rewritten to the API's base URL host.

The serializer now calls `obj.file.url` (regenerates a fresh presigned URL using the current `MINIO_ENDPOINT`) rather than serving the stale `s3_url` stored in the database. This means existing records with a wrong host are automatically fixed on next request without any database migration.

**Trade-off:** Presigned URLs expire after 3600 seconds (`AWS_QUERYSTRING_EXPIRE`). A checklist opened more than an hour after the response was last fetched will have broken image links. The proper fix is to either increase the expiry, disable `AWS_QUERYSTRING_AUTH` for development, or stream media through the Django API (which can re-sign on every request) — none of which were prioritised.

### 3.3 Dependency injection — `injectable` code-gen + manual fallback

Most singletons are registered by `injectable`'s code-generated `injection.config.dart`. However, the offline layer (`JobCacheRepository`, `OfflineSyncService`) was added after the initial code-gen pass, and triggering `build_runner` during active development introduced repeated "dirty generated files" hot-reload issues. These services are therefore registered manually in `configureDependencies()` with a `getIt.isRegistered<T>()` guard:

```dart
if (!getIt.isRegistered<JobCacheRepository>()) {
  getIt.registerLazySingleton<JobCacheRepository>(
    () => JobCacheRepository(getIt<AppDatabase>()),
  );
}
```

**Trade-off:** Two registration systems in one file is inconsistent. With more time, all services would be annotated with `@lazySingleton` and code-generated uniformly, eliminating the manual block.

### 3.4 Real-time: WebSocket for chat, FCM for notifications

Chat uses Django Channels WebSocket connections authenticated by JWT. Each conversation has its own `chat_<id>` channel group; messages are broadcast to all group members.

Push notifications use FCM via `firebase-admin` on the backend. Device tokens are stored in a `DeviceToken` model and updated on login. Notification delivery is a Celery task so the API response returns immediately without waiting for FCM.

**Trade-off:** The `docker-compose.yml` runs Gunicorn (WSGI), which does not support WebSockets. Chat in the Docker setup works only in polling mode. Switching the Docker API service to Daphne (ASGI) would fix this but was not done because the primary development workflow runs the Django server directly, not in Docker.

### 3.5 Invitation flow — direct account creation

Originally, inviting a technician generated a time-limited token link. This was changed to direct account creation with a temporary password (`123456`) for two reasons:

1. Technicians in the field rarely check email promptly, and expired tokens were a friction point.
2. The manager already has the context to hand the credential directly (phone call, in person).

The manager sees the generated email + temporary password in a credentials dialog immediately after creation and can share it however is convenient. The technician can change the password via Profile → Change Password after first login.

**Trade-off:** The temporary password is hardcoded and the same for every new account. There is no first-login forced-reset flow. A stronger implementation would generate a random temporary password per account and surface a mandatory password-change screen on first login.

---

## 4. What we'd do differently with more time

### 4.1 Unify the offline cache into typed Drift tables

`local_kv` works, but querying nested JSON fields in SQLite is brittle. Typed tables (`JobSummaryTable`, `JobDetailTable`, `ChecklistDraftTable`) would give compile-time schema safety, indexed queries (e.g. "all jobs for technician X on day Y"), and proper foreign keys. The migration path from `local_kv` is straightforward but requires a `build_runner` pass and a schema version bump.

### 4.2 WebSocket-push job status updates

When a manager cancels or reassigns a job, the technician's device does not update until the next manual pull-to-refresh. The fix is a single `group_send` call in the job cancel/reassign view:

```python
await channel_layer.group_send(
    f'technician_{job.assigned_technician_id}',
    {'type': 'job.status_changed', 'job_id': job.id, 'status': 'cancelled'},
)
```

The Flutter app's WebSocket handler already processes channel messages for chat; extending it to handle `job.status_changed` messages and update the local cache would be a small addition.

### 4.3 Streaming media through the API instead of direct MinIO presigned URLs

Presigned URLs expire and embed the MinIO host, causing the `MINIO_ENDPOINT` / `PUBLIC_STORAGE_BASE_URL` / `MediaUrl.resolve()` three-layer rewrite complexity. A `/api/jobs/{id}/media/{media_id}/` proxy endpoint that re-signs and streams the file would eliminate all of that and would also allow proper access control (only the assigned technician and managers can view a job's media, not anyone with the URL).

### 4.4 Forced password change on first login

New technician accounts are created with the temporary password `123456`. There is no in-app enforcement to change it. A `must_change_password` boolean field on the user model, checked at login, would redirect to a password-change screen before the app becomes usable.

### 4.5 Checklist conflict resolution — version scalar instead of timestamp comparison

The current conflict detection fetches the full `JobDetail` from the server to compare `checklistResponse.updatedAt` timestamps. A lightweight `server_version` integer on the checklist response (incremented on every write) would let the client store a single integer per draft instead of a full ISO timestamp, and the conflict check could be a cheap `GET /jobs/{id}/checklist/version/` endpoint rather than a full detail fetch.

### 4.6 Comprehensive backend test coverage

The Flutter test suite has 93 tests covering models, offline cache, sync logic, and widgets. The Django backend has no automated tests. Priority additions would be:

- `JobListCreateView` — pagination, technician-scoping, date-range filtering
- `JobStartView` — coordinate binding, distance checks, permission guard
- `BaseJobMediaUploadView` — file upload, bucket creation, retry on `NoSuchBucket`
- `InvitationListCreateView` — duplicate email guard, group assignment, temp-password response
- `OfflineSyncService` equivalents in DRF integration tests

### 4.7 Daphne in Docker compose by default

Swapping Gunicorn for Daphne in `docker-compose.yml` would make real-time chat work out of the box in the Docker setup, removing a surprising discrepancy between Docker and local-dev behaviour.
