# TASK_PLAN — PocketLedger (Build Tracker)

Rule: Complete ONE phase at a time. Run `flutter analyze`, `flutter test`, test on physical phone, review `git diff`, then commit before checking off a phase.

## Phase 0 — Skeleton, Strict Lints & CI
- [x] Initialize Flutter project (`expense_tracker`) and Git repo
- [x] Add `PRD.md`, `ARCHITECTURE.md`, `TASK_PLAN.md`, and `.gitignore` entry for `.env.json`
- [x] Create feature-first folder structure under `lib/`
- [x] Configure strict `analysis_options.yaml` (`strict-casts`, `strict-inference`, `strict-raw-types`)
- [x] Add `.github/workflows/ci.yml` (`dart format`, `flutter analyze`, `flutter test`)
- [x] Commit: `chore: setup architecture skeleton, lint rules, and CI`

## Phase 1 — Design System & Navigation Shell
- [x] Create Light/Dark theme tokens (`#F8FAFC` / `#0F172A`, single Teal/Emerald accent, `tabularFigures`)
- [x] Build bottom navigation shell (`Home`, `Analytics`, `Settings`) with placeholder states
- [x] Verify clean spacing and contrast on physical Android phone
- [x] Commit: `feat(theme): add design tokens and navigation shell`

## Phase 2 — Domain Models + Fake Repo CRUD + Quick Add Parser (Vertical Slice #1)
- [x] Create `Expense`, `Budget`, enums (`freezed`) using `int amountMinor`
- [x] Implement `QuickAddParser` (`"chai 250 food"`) + 6+ unit tests
- [x] Create abstract `ExpenseRepository` + in-memory fake repo + Riverpod notifier
- [x] Build `HomeScreen` (Safe-to-Spend card placeholder, Empty state, list) & `QuickAddSheet`
- [x] Commit: `feat(expenses): add domain models, quick-add parser, and CRUD UI`

## Phase 3 — Offline Storage with Drift (SQLite)
- [x] Define Drift `Expenses` and `ExchangeRates` tables + DAOs + codegen
- [x] Replace fake repo with `ExpenseRepositoryImpl` backed by Drift
- [x] Test Airplane Mode add/edit/delete + force-close restart persistence
- [x] Add repository unit tests using in-memory Drift DB
- [x] Commit: `feat(db): persist expenses offline with Drift`

## Phase 4 — Multi-Currency (`Dio` + Cache) & Safe-to-Spend Engine
- [ ] Setup `Dio` client with timeout & retry interceptor + `AppConfig`
- [ ] Fetch live rates (`USD`, `EUR`, `GBP`, `PKR`), cache in Drift, fall back offline
- [ ] Implement `SafeToSpendCalculator` + edge-case unit tests (month end, rounding, zero budget)
- [ ] Commit: `feat(currency): add Dio rate caching and safe-to-spend engine`

## Phase 5 — Receipt Vault & Recurring Bills
- [ ] Add compressed receipt capture (`image_picker`) saved to local app directory + warranty date
- [ ] Add recurring bills table/UI strip for upcoming due dates
- [ ] Commit: `feat(receipts): add receipt vault with warranty tags and recurring bills`

## Phase 6 — Supabase Auth, Private Storage & Sync Queue
- [ ] Create Supabase project, run SQL migrations + RLS policies + private `receipts` bucket
- [ ] Configure `.env.json` with `--dart-define-from-file=.env.json` (gitignored)
- [ ] Implement `ExpenseRemoteDataSource` + `SyncEngine` (upload receipt → upsert row → LWW pull)
- [ ] Add manual "Sync Now" + connectivity listener + `SyncBadge` states + mocktail sync tests
- [ ] Test offline edit → back online → confirm Supabase DB & Storage match latest version
- [ ] Commit: `feat(sync): add Supabase auth, private receipt upload, and offline sync`

## Phase 7 — Analytics, Biometric Lock & Paywall Gate
- [ ] Build `AnalyticsScreen` with `fl_chart` (monthly trend + category breakdown)
- [ ] Add optional `local_auth` Lock Gate screen
- [ ] Add `FeatureGate` (`isPro` Riverpod provider), Paywall sheet, and Pro-gated CSV export
- [ ] Commit: `feat(pro): add analytics charts, biometric lock, and paywall gate`

## Phase 8 — Tests, CI Green & Portfolio Packaging
- [ ] Reach 15–20+ passing Unit & Widget tests (`flutter_test` + `mocktail`)
- [ ] Confirm GitHub Actions CI badge is green on GitHub
- [ ] Add Excalidraw architecture diagram, screenshots/GIF, README ("Decisions & trade-offs"), and 60s English Loom video
- [ ] Commit: `docs: add architecture diagram, demo GIF, and README`