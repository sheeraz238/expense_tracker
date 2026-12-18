# PRD — PocketLedger (Offline-First Multi-Currency Expense Tracker)

## 1. Problem & Target User
Remote workers, freelancers, and budget-conscious users spend across multiple currencies (`USD`, `EUR`, `GBP`, `PKR`) and often face unstable internet. Existing trackers feel boring because entry takes too many taps, offline saves get lost, and monthly totals fail to guide daily spending.

**Goal:** Make logging an expense take under 3 seconds offline, convert currencies reliably, show a clear daily safe-to-spend number, and sync cleanly to the cloud once online.

## 2. Core Sticky Features (MVP v1)
1. **3-Second Quick Add (Smart Text Parser):** Single input line like `"chai 250 food"` or `"uber 12.50 usd transport"` parsed offline via rules into `amount`, `currency`, `category`, and `title` (plus manual override chips).
2. **Safe-to-Spend Today Card:** Shows `remaining monthly budget / remaining days in month` instead of only a passive total.
3. **Offline-First + Sync Status Badge:** Works 100% in Airplane Mode using Drift (SQLite). Subtle status pill (`Synced`, `2 Pending`, `Syncing...`, `Sync Issue`) shows exact state.
4. **Multi-Currency Conversion:** Support `USD`, `EUR`, `GBP`, `PKR` with live rates via Dio + local cached fallback when offline.
5. **Receipt Vault + Warranty Tag:** Attach compressed receipt image with optional warranty/return expiry date.
6. **Upcoming Recurring Bills:** Track recurring expenses (rent, internet, subscriptions) with due-date countdown.
7. **Analytics & Biometric Lock:** Monthly trend + category breakdown (`fl_chart`), plus optional Fingerprint/FaceID lock (`local_auth`).

## 3. Out of Scope for v1 (Later v2)
- Bank auto-sync / SMS scraping
- OCR receipt text extraction
- AI voice parsing
- Group bill splitting
- Real payment billing integration (v1 uses a mock `isPro` FeatureGate + polished Paywall UI)

## 4. Monetization Model (Free vs. Pro Gate)
| Feature | Free | Pro (Small Sub / One-Time) |
| :--- | :---: | :---: |
| Unlimited offline expenses + Quick Add + Safe-to-Spend | Yes | Yes |
| Currencies & Budgets | 1 base currency, 1 budget | Multi-currency + unlimited category budgets |
| Cloud Sync (Supabase) + Receipt Vault backup | Local only | Auto cloud sync + conflict recovery + private receipt backup |
| Recurring Bills & Analytics | Basic monthly view | Full trend insights + subscription leak alerts |
| CSV Export + Biometric App Lock | No | Yes |

*Note:* Keep `FeatureGate` abstracted behind a Riverpod provider so RevenueCat / Play Billing can plug in later without touching UI screens.

## 5. Screens & Required UI States
Every screen must handle **Loading**, **Empty**, **Data/Success**, and **Error/Offline** states:
1. **Lock Gate Screen** (only shown when App Lock is enabled)
2. **Home Screen:** Safe-to-Spend card, Sync status badge, upcoming bills strip, recent expenses list, `+` FAB
3. **Quick Add / Edit Bottom Sheet:** Smart text bar, numeric keypad-ready amount field, currency, category chips, date, receipt photo + warranty toggle
4. **Analytics Screen:** Monthly spend bar/line chart, category breakdown
5. **Settings & Paywall Screen:** Base currency, budget editor, App Lock toggle, manual "Sync Now", CSV export, Auth (Sign in for Cloud Sync), Pro preview toggle