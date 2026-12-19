-- Phase 6: Expenses + private receipt storage.
--
-- IMPORTANT: The `receipts` Storage bucket itself is NOT created by this SQL.
-- Create it as a PRIVATE bucket named `receipts` in the Supabase Dashboard
-- (Storage -> New bucket -> Private). The policies below then restrict every
-- object to its owning user using the `{auth.uid()}/{expense_id}.jpg` path.
--
-- Apply this migration in the Supabase SQL editor or with `supabase db push`.

-- ---------------------------------------------------------------------------
-- Expenses table (Postgres mirror; local-only columns are not stored remotely)
-- ---------------------------------------------------------------------------
create table if not exists public.expenses (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  title text not null,
  amount_minor bigint not null check (amount_minor > 0),
  currency_code text not null check (currency_code in ('USD', 'EUR', 'GBP', 'PKR')),
  category text not null check (category in ('food', 'transport', 'bills', 'shopping', 'health', 'other')),
  expense_date timestamptz not null,
  receipt_remote_path text,
  warranty_expires_at timestamptz,
  is_deleted boolean not null default false,
  updated_at timestamptz not null default timezone('utc', now())
);

-- Delta pull and LWW conflict lookups filter by user and order by updated_at.
create index if not exists expenses_user_id_updated_at_idx
  on public.expenses (user_id, updated_at);

-- ---------------------------------------------------------------------------
-- Row Level Security: users can only read/write their own expense rows.
-- ---------------------------------------------------------------------------
alter table public.expenses enable row level security;

create policy "Users manage own expenses"
  on public.expenses
  for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ---------------------------------------------------------------------------
-- Private receipts bucket policies.
-- Path format: `{auth.uid()}/{expense_id}.jpg`.
-- ---------------------------------------------------------------------------
create policy "Users read own receipts"
  on storage.objects
  for select
  to authenticated
  using (
    bucket_id = 'receipts'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create policy "Users upload own receipts"
  on storage.objects
  for insert
  to authenticated
  with check (
    bucket_id = 'receipts'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create policy "Users update own receipts"
  on storage.objects
  for update
  to authenticated
  using (
    bucket_id = 'receipts'
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id = 'receipts'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create policy "Users delete own receipts"
  on storage.objects
  for delete
  to authenticated
  using (
    bucket_id = 'receipts'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

  grant select, insert, update, delete on table public.expenses to authenticated;
