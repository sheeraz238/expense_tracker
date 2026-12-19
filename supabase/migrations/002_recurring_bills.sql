-- Phase 6b: Recurring bills cloud sync.
--
-- Documents the `public.recurring_bills` table already created in Supabase.
-- Apply this migration in the Supabase SQL editor or with `supabase db push`.

-- ---------------------------------------------------------------------------
-- Recurring bills table (Postgres mirror; local-only columns are not stored)
-- ---------------------------------------------------------------------------
create table if not exists public.recurring_bills (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  title text not null check (length(trim(title)) > 0),
  amount_minor bigint not null check (amount_minor > 0),
  currency_code text not null check (currency_code in ('USD', 'EUR', 'GBP', 'PKR')),
  category text not null check (category in ('food', 'transport', 'bills', 'shopping', 'health', 'other')),
  due_day_of_month smallint not null check (due_day_of_month between 1 and 31),
  is_active boolean not null default true,
  is_deleted boolean not null default false,
  updated_at timestamptz not null default timezone('utc', now())
);

-- Delta pull and LWW conflict lookups filter by user and order by updated_at.
create index if not exists recurring_bills_user_id_updated_at_idx
  on public.recurring_bills (user_id, updated_at);

-- ---------------------------------------------------------------------------
-- Row Level Security: users can only read/write their own recurring bills.
-- ---------------------------------------------------------------------------
alter table public.recurring_bills enable row level security;

create policy "Users manage own recurring bills"
  on public.recurring_bills
  for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

grant select, insert, update, delete on table public.recurring_bills to authenticated;
