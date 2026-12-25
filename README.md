# PocketLedger
> **Note:** This public repository showcases the v1 architecture of PocketLedger (offline-first Flutter, Riverpod, Drift, Supabase, integer minor-unit math). The commercial v2 release (Pro tier, cloud sync & AI voice) is maintained privately.

Offline-first Flutter expense tracker for logging spending in under three seconds, tracking recurring bills and monthly budgets in USD, EUR, GBP, and PKR, and syncing to Supabase when a connection is available.

[![CI](https://github.com/sheeraz238/expense_tracker/actions/workflows/ci.yml/badge.svg)](https://github.com/sheeraz238/expense_tracker/actions/workflows/ci.yml)

## Screenshots

| Home | Analytics |
| --- | --- |
| ![Home screen with Safe to Spend card and recent expenses](docs/screenshots/home.jpg) | ![Monthly analytics with category breakdown](docs/screenshots/analytics.jpg) |
| **Quick Add** | **Settings** |
| ![Quick Add bottom sheet](docs/screenshots/quick_add.jpg) | ![Budget and currency settings](docs/screenshots/settings.jpg) |

## Features

- **Quick Add parser:** rule-based offline entry such as `chai 250 food` or `uber 12.50 usd transport` extracts amount, currency, category, and title, with manual override chips for corrections. Expenses can also be edited and soft-deleted.
- **Integer money math:** amounts are stored and aggregated as integer minor units (`int amountMinor`). Quick Add text is parsed directly to integer minor units by `QuickAddParser.parseAmountMinor`, and currency figures use tabular figures.
- **Safe to Spend Today:** the Home card divides the remaining monthly budget across the remaining days in the month (today included). If FX rates are unavailable, it shows a clear status and skips unconvertible expenses instead of mixing currencies.
- **Multi-currency budgeting:** live exchange rates are fetched through Dio, cached in Drift, and reused offline. Supported currencies are `USD`, `EUR`, `GBP`, and `PKR`. Budget and base currency are editable in Settings and persisted with `shared_preferences`.
- **Receipt vault and warranty tags:** attach a compressed receipt photo (max width 1600 px, JPEG quality 75) stored in the app documents `receipts/` directory, with an optional warranty or return expiry date.
- **Recurring bills:** track bills with a due day of month, view an upcoming bills strip with countdowns, and manage them from a sheet. Recurring bills sync alongside expenses.
- **Monthly analytics:** switch months, view total spending in the base currency, and see category totals with percentages (sorted descending and allocated with integer largest-remainder math so they sum to 100 when there is convertible spending). A custom `CustomPainter` renders the donut and category bars. Months with no convertible spending show an empty state, and expenses skipped for missing FX rates are called out separately.
- **Offline-first cloud sync:** Drift SQLite is the local source of truth. A single-flight sync engine pushes local changes and pulls remote deltas for expenses and recurring bills, with a sync badge showing current state. Supabase Auth supports email/password sign-up, sign-in, and sign-out.
- **Settings:** edit the monthly budget with inline validation and saved confirmation, switch the base currency, sign in or out, and run a manual sync.

## Architecture

```mermaid
flowchart LR
  UI["Presentation\nFlutter widgets + Riverpod"] --> DOMAIN["Pure Dart Domain\nModels, parsers, calculators, repository contracts"]
  DOMAIN --> DATA["Data\nRepository implementations and adapters"]
  DATA --> DRIFT["Drift / SQLite\nExpenses, exchange rates, recurring bills"]
  DATA --> PREFS["SharedPreferences\nBudget, base currency, sync cursors"]
  DATA --> DIO["Dio + connectivity_plus\nFX rates API"]
  DATA --> SUPA["Supabase\nAuth, PostgREST, private Storage"]
```

Folder discipline: every file under `lib/features/*/domain/` is pure Dart with zero `flutter`, `drift`, `dio`, or `supabase_flutter` imports. Domain code owns entities, parsing, conversion, safe-to-spend, analytics math, and repository contracts. Widgets read Riverpod providers and do not talk to SQLite, Supabase, or Dio directly; the data layer implements the domain contracts.

## Offline-First Sync & Data Integrity

- **Single-flight engine:** `SyncEngine` shares one in-flight run across overlapping sync calls. Expenses and recurring bills are processed in separate sections, so a failure in one domain does not block push or pull in the other.
- **Push, then pull:** each domain pushes pending rows first and then pulls remote updates where `updated_at` is greater than the stored cursor (minus a one-second overlap window).
- **Last-Write-Wins:** conflicts compare `updated_at` in UTC. A newer remote row is not overwritten by a stale local push, and a pull only applies a remote row when it is strictly newer than the local row.
- **Concurrent-edit guards:** push completion uses `markSyncedIfUnchanged(expectedUpdatedAt)` and `setReceiptRemotePathIfUnchanged(expectedUpdatedAt)`. Updating the receipt remote path does not bump `updatedAt`, so a local edit made while a sync is in flight stays pending.
- **Receipt upload order:** for expenses with a local receipt and no remote path yet, the compressed image is uploaded to private Supabase Storage before the expense row is upserted.
- **Retry cap:** failed rows increment `retryCount` and continue to later rows. Automatic sync skips rows once `retryCount >= 5`; manual "Sync Now" retries all pending rows.
- **Dual pull cursors:** expenses and bills keep separate cursors, stored with the associated user ID. Each cursor advances only to the maximum returned remote `updated_at` and stays unchanged when a pull returns zero rows. Switching users clears both cursors and performs a full pull.
- **Soft deletes:** deleting an expense or bill sets `is_deleted = true` with a fresh `updated_at` and pending sync status. Local-only columns such as receipt local paths, sync status, and retry counts are never sent to Postgres.

## Database, Migrations & Security

### Drift (local SQLite)

`AppDatabase` is currently at `schemaVersion == 3` and owns `Expenses`, `ExchangeRates`, and `RecurringBills` tables with DAOs for each.

- **v1 → v2:** `createTable(recurringBills)`.
- **v2 → v3:** `addColumn(recurringBills, recurringBills.retryCount)`.
- The upgrade uses `if (from < 2) ... else if (from < 3) ...`, so a direct v1 → v3 upgrade creates the full `recurring_bills` table (including `retry_count`) and skips the separate `addColumn`. This avoids duplicate-column failures on direct upgrades.

### Supabase (Postgres + Storage)

Migrations live in `supabase/migrations/` and are applied in order:

1. `001_expenses_and_receipts.sql` creates `public.expenses`, a `(user_id, updated_at)` index, row-level security policies using `auth.uid() = user_id`, storage policies for the private `receipts` bucket, and grants `select, insert, update, delete` on `public.expenses` to `authenticated`.
2. `002_recurring_bills.sql` creates `public.recurring_bills` with the same ownership pattern, index, RLS policy, and `authenticated` grants.

Both tables enforce positive `amount_minor`, allowed currency/category values, and an index on `(user_id, updated_at)` for delta pulls. The `receipts` Storage bucket itself is not created by SQL; create it as a private bucket in the Supabase Dashboard. Storage policies restrict objects to paths where `(storage.foldername(name))[1] = auth.uid()::text`, matching `{user_id}/{expense_id}.jpg`.

## Engineering Decisions & Trade-offs

- **Integer minor units instead of floating-point money:** parsing and storage use integers, so there is no `double * 100` conversion drift. Same-currency conversion returns the exact integer. Cross-currency conversion applies the rate ratio once and rounds to the nearest minor unit.
- **`CustomPainter` charts instead of `fl_chart`:** the analytics donut and category bars are painted directly with theme tokens from `lib/core/theme/app_chart_palette.dart`. This adds no chart dependency and keeps widget tests deterministic.
- **Single-account-per-device Drift database (v1):** local tables do not carry `user_id`. Sign-out warns when unsynced rows exist and keeps pending rows on device until that user signs back in. On a shared device, switching accounts could expose prior local rows if unsynced data remains. Multi-account local scoping with a `user_id` column is deferred to v2.
- **Sanitized errors:** `AppErrorMapper` converts PostgREST (including `42501` permission errors), Storage, Auth, socket, timeout, and TLS failures into short user-facing messages. Raw technical details are logged only through `ErrorLogger` when `kDebugMode` is true and are never rendered in Settings or other UI.
- **Graceful FX fallback:** with no FX API configured, the Home card shows `Base currency only`. With an API configured it shows `Checking exchange rates...`, `Cached rates`, or `Live rates`; on failure it shows `Rates offline • cached` when a snapshot is retained and `Rates offline • base currency only` otherwise. Expenses with missing rates are skipped and reported in analytics instead of being summed across currencies.
- **Optimistic preference writes:** `UserPreferencesController` updates UI state immediately and reverts if the store write fails. Changing the base currency does not auto-convert the saved numeric budget; the budget figure remains the same number in the new currency.

## Local Setup & Run

PocketLedger runs offline without any secrets. Cloud sync and live FX rates are enabled by compile-time values from `.env.json`.

1. Copy `.env.example.json` to `.env.json` and fill in the values you need:

   ```json
   {
     "SUPABASE_URL": "https://your-project-ref.supabase.co",
     "SUPABASE_ANON_KEY": "your-supabase-anon-key",
     "CURRENCY_API_BASE_URL": "https://api.example.com/v1",
     "CURRENCY_API_KEY": "your-currency-api-key"
   }
   ```

   `.env.json` is gitignored. Use only the Supabase public `anon` key in the client; never use a `service_role` key.

2. Set up Supabase (skip if you only want local offline use):
   - Create a Supabase project.
   - Run `supabase/migrations/001_expenses_and_receipts.sql` and then `supabase/migrations/002_recurring_bills.sql` in the SQL editor (or apply them with the Supabase CLI).
   - Create a **private** Storage bucket named `receipts` in the Supabase Dashboard.
   - Under Authentication, enable the Email provider.

3. Install dependencies and run:

   ```sh
   flutter pub get
   flutter run --dart-define-from-file=.env.json
   ```

4. Quality checks:

   ```sh
   dart format --output=none --set-exit-if-changed .
   flutter analyze
   flutter test
   ```

5. Release ARM64 APK:

   ```sh
   flutter build apk --release --target-platform android-arm64 --dart-define-from-file=.env.json
   ```

   The APK is written under `build/app/outputs/flutter-apk/`, which is ignored by Git.

## Testing & CI

The repository contains **144 passing tests across 28 test files**, covering the Quick Add parser, safe-to-spend and analytics calculators, currency conversion and caching, Drift migrations, expense and bill repositories, sync engine behavior and delta cursors, receipt storage, preference persistence, error mapping, and widget tests for Home, Quick Add, Analytics, Bills, and Settings.

`.github/workflows/ci.yml` runs on pushes and pull requests targeting `main` using Flutter stable:

1. `flutter pub get`
2. `dart format --output=none --set-exit-if-changed .`
3. `flutter analyze`
4. `flutter test`

## Roadmap (Post-v1)

- **Locale-suggested default currency on first launch:** read `PlatformDispatcher.instance.locale.countryCode` and suggest a matching currency with a one-tap accept or change. Never force the choice, and do not require GPS or IP lookup.
- **Cloud-synced user preferences:** store budget and base currency preferences in a `profiles` table so they follow the user across devices.
- **Multi-account local scoping:** add `user_id` to local Drift tables to isolate cached rows between accounts on a shared device.
- **On-demand receipt thumbnails:** download and cache receipt thumbnails on new devices when needed, rather than relying only on locally uploaded paths.

## License

MIT © 2026 sheeraz238. See [LICENSE](LICENSE).
