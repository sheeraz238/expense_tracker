# ARCHITECTURE — PocketLedger

## 1. Tech Stack
- **Framework:** Flutter (stable) & Dart (null safety, strict linting)
- **State Management:** Riverpod (`flutter_riverpod`)
- **Models & Serialization:** `freezed`, `json_annotation` (`build_runner`, `json_serializable`)
- **Local DB (Source of Truth):** Drift (SQLite) (`drift`, `sqlite3_flutter_libs`, `drift_dev`)
- **Backend (Cloud Sync & Auth):** Supabase (`supabase_flutter`: PostgreSQL + Auth + Private Storage)
- **Networking (Currency API):** `dio` with timeout & retry interceptor + `connectivity_plus`
- **Charts / Media / Security:** `fl_chart`, `image_picker`, `local_auth`, `flutter_secure_storage`
- **Utilities:** `uuid`, `intl`, `path_provider`
- **Testing:** `flutter_test`, `mocktail`

*Always add packages via `flutter pub add` so compatible latest versions are resolved.*

## 2. Clean Architecture Folder Structure (Feature-First)
```text
lib/
├── core/
│   ├── config/         # AppConfig (--dart-define env reading)
│   ├── database/       # Drift AppDatabase, tables, DAOs
│   ├── errors/         # Failure & exception types
│   ├── network/        # Dio client, retry interceptor, connectivity service
│   ├── theme/          # Light/Dark ThemeData, tokens, tabularFigures text style
│   └── widgets/        # Shared reusable UI widgets (SyncBadge, EmptyStateView)
├── features/
│   ├── expenses/
│   │   ├── domain/     # Pure Dart entities, enums, ExpenseRepository contract, QuickAddParser, SafeToSpendCalculator
│   │   ├── data/       # ExpenseLocalDataSource (Drift), ExpenseRemoteDataSource (Supabase), SyncEngine, ExpenseRepositoryImpl
│   │   └── presentation/ # Riverpod providers/notifiers, HomeScreen, QuickAddSheet, ExpenseTile
│   ├── currency/       # domain / data (Dio + Drift cache) / presentation
│   ├── bills/          # domain / data / presentation (recurring bills)
│   ├── analytics/      # presentation (reads from expenses providers + fl_chart)
│   ├── settings/       # Auth, preferences, App Lock, CSV export
│   └── paywall/        # FeatureGate provider (isPro) + PaywallScreen
└── main.dart
```

## 3. Non-Negotiable Engineering Rules
1. **Strict Layer Boundaries:** Files inside `domain/` MUST NEVER import `flutter`, `drift`, `dio`, or `supabase_flutter`. Pure Dart only.
2. **Money Precision:** ALWAYS store amounts as `int amountMinor` (cents/paisa; e.g. `$12.50 = 1250`). Never use `double` for money storage or arithmetic. Convert to formatted decimal strings strictly in the presentation layer. (v1 currencies `USD`, `EUR`, `GBP`, `PKR` all use 2 minor decimals.)
3. **Offline-First Source of Truth:** UI always reads from Drift (local DB). Writes save to Drift first with `syncStatus = pending`, then trigger background/opportunistic sync to Supabase. Never block UI waiting for network.
4. **No Hard Deletes Before Sync:** Use soft deletes (`isDeleted = true`, `updatedAt = nowUtc`, `syncStatus = pending`). Only physically purge after confirmed server sync.
5. **UI Cleanliness:** Zero database, Supabase, or Dio calls inside Widgets. Zero hardcoded colors or raw text styles in feature widgets—pull from `core/theme/`. Always apply `FontFeature.tabularFigures()` to currency numbers.
6. **Secrets & Security:**
   - Never commit `.env`, Supabase URL/keys, or API keys to Git. Pass via `--dart-define-from-file=.env.json` (gitignored).
   - NEVER use Supabase `service_role` key in the Flutter client—use only the public `anon` key protected by RLS.
   - Keep the `receipts` Storage bucket **private**; path format: `{user_id}/{expense_id}.jpg`.
7. **Code Quality:** Maintain zero warnings under `flutter analyze` with strict analyzer rules (`strict-casts`, `strict-inference`, `strict-raw-types`).

## 4. Database & Sync Schema

### Expenses Table (`expenses` — Postgres + Drift mirror)
| Column | Type | Notes |
| :--- | :--- | :--- |
| `id` | `UUID` / `TEXT` PK | Generated client-side (`uuid`) for offline creation |
| `user_id` | `UUID` (Supabase) | Enforced by RLS (`auth.uid() = user_id`) |
| `title` | `TEXT` | Non-empty description |
| `amount_minor` | `BIGINT` / `INTEGER` | Positive integer minor units (cents/paisa) |
| `currency_code` | `TEXT` | `USD`, `EUR`, `GBP`, `PKR` |
| `category` | `TEXT` | `food`, `transport`, `bills`, `shopping`, `health`, `other` |
| `expense_date` | `TIMESTAMPTZ` / `INT` | When user spent the money |
| `receipt_local_path` | `TEXT` nullable | **Local Drift only** |
| `receipt_remote_path` | `TEXT` nullable | Private Storage object path |
| `warranty_expires_at` | `TIMESTAMPTZ` nullable | Optional warranty/return date |
| `is_deleted` | `BOOLEAN` | Soft delete flag |
| `updated_at` | `TIMESTAMPTZ` | UTC timestamp for Last-Write-Wins conflict resolution |
| `sync_status` | `TEXT` | **Local Drift only:** `pending`, `synced`, `failed` |
| `retry_count` | `INTEGER` | **Local Drift only:** backoff tracking |

### Conflict Resolution & Sync Order
1. **Push pending queue:** For each local row where `sync_status != 'synced'`:
   - If `receipt_local_path != null` and `receipt_remote_path == null`, upload compressed image to Supabase Storage **first** and save `receipt_remote_path`.
   - Upsert row to Supabase Postgres (if remote `updated_at` is newer than local `updated_at`, keep remote copy instead of overwriting).
   - On success, mark local `sync_status = 'synced'`, reset `retry_count`. On failure, mark `failed`, increment `retry_count`, retry with backoff.
2. **Pull updates:** Query Supabase rows where `updated_at > lastPulledAtUtc`, merge into Drift using Last-Write-Wins (`updated_at`).

### Supabase RLS Policy Concept (All User Tables)
```sql
alter table public.expenses enable row level security;

create policy "Users manage own expenses"
on public.expenses
for all
using (auth.uid() = user_id)
with check (auth.uid() = user_id);
```

## 5. Testing & CI Expectations
- Minimum 15–20 meaningful Unit & Widget tests (`flutter_test` + `mocktail`), focusing on `QuickAddParser`, `SafeToSpendCalculator`, currency conversion rounding, `ExpenseRepositoryImpl` sync/conflict logic, and Quick Add / Home empty-data states.
- GitHub Actions (`.github/workflows/ci.yml`) runs on every push/PR:
  1. `dart format --output=none --set-exit-if-changed .`
  2. `flutter analyze`
  3. `flutter test`