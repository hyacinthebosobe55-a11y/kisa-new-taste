-- KISA New Taste — schéma initial Supabase / PostgreSQL
-- À exécuter dans Supabase > SQL Editor. Ne jamais mettre de clé secrète dans le dépôt.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  role text not null default 'employee'
    check (role in ('admin','manager','cashier','production','employee')),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at before update on public.profiles
for each row execute function public.set_updated_at();

-- Crée automatiquement un profil employé à l'inscription.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, full_name, role)
  values (new.id, coalesce(new.raw_user_meta_data->>'full_name',''), 'employee')
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute function public.handle_new_user();

create or replace function public.has_any_role(allowed_roles text[])
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.active = true and p.role = any(allowed_roles)
  );
$$;

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text,
  sku text unique,
  unit text not null default 'pièce',
  sale_price numeric(14,2) not null default 0 check (sale_price >= 0),
  stock_quantity numeric(14,3) not null default 0 check (stock_quantity >= 0),
  low_stock_threshold numeric(14,3) not null default 10 check (low_stock_threshold >= 0),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.suppliers (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  contact_name text,
  phone text,
  address text,
  notes text,
  created_at timestamptz not null default now()
);

create table if not exists public.production_batches (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products(id),
  production_date date not null default current_date,
  quantity numeric(14,3) not null check (quantity > 0),
  unit_cost numeric(14,2) not null default 0 check (unit_cost >= 0),
  total_cost numeric(14,2) generated always as (quantity * unit_cost) stored,
  notes text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

create table if not exists public.purchases (
  id uuid primary key default gen_random_uuid(),
  supplier_id uuid references public.suppliers(id) on delete set null,
  supplier_name text,
  purchase_date date not null default current_date,
  total_amount numeric(14,2) not null default 0 check (total_amount >= 0),
  payment_status text not null default 'unpaid'
    check (payment_status in ('unpaid','partial','paid')),
  notes text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

create table if not exists public.purchase_items (
  id uuid primary key default gen_random_uuid(),
  purchase_id uuid not null references public.purchases(id) on delete cascade,
  item_name text not null,
  quantity numeric(14,3) not null check (quantity > 0),
  unit_cost numeric(14,2) not null check (unit_cost >= 0),
  line_total numeric(14,2) generated always as (quantity * unit_cost) stored
);

create table if not exists public.sales (
  id uuid primary key default gen_random_uuid(),
  sale_date timestamptz not null default now(),
  customer_name text,
  customer_category text,
  total_amount numeric(14,2) not null default 0 check (total_amount >= 0),
  payment_method text check (payment_method in ('cash','mobile_money','bank','other')),
  payment_status text not null default 'paid'
    check (payment_status in ('unpaid','partial','paid')),
  notes text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

create table if not exists public.sale_items (
  id uuid primary key default gen_random_uuid(),
  sale_id uuid not null references public.sales(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  product_name text not null,
  quantity numeric(14,3) not null check (quantity > 0),
  unit_price numeric(14,2) not null check (unit_price >= 0),
  line_total numeric(14,2) generated always as (quantity * unit_price) stored
);

create table if not exists public.stock_movements (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products(id),
  movement_type text not null check (movement_type in ('opening','production','purchase','sale','adjustment','loss')),
  quantity_change numeric(14,3) not null check (quantity_change <> 0),
  reference text,
  notes text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

create table if not exists public.employees (
  id uuid primary key default gen_random_uuid(),
  full_name text not null,
  position text,
  phone text,
  email text,
  start_date date,
  status text not null default 'active' check (status in ('active','inactive')),
  notes text,
  created_at timestamptz not null default now()
);

create table if not exists public.partners (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  contact_name text,
  phone text,
  contribution_description text,
  notes text,
  created_at timestamptz not null default now()
);

create table if not exists public.investors (
  id uuid primary key default gen_random_uuid(),
  full_name text not null,
  phone text,
  email text,
  invested_amount numeric(14,2) not null default 0 check (invested_amount >= 0),
  participation_percent numeric(5,2) not null default 0 check (participation_percent between 0 and 100),
  notes text,
  created_at timestamptz not null default now()
);

-- La base de calcul (bénéfice net ou autre) est enregistrée explicitement :
-- le système ne doit pas confondre chiffre d'affaires et bénéfice distribuable.
create table if not exists public.gain_distributions (
  id uuid primary key default gen_random_uuid(),
  distribution_date date not null default current_date,
  calculation_basis text not null check (calculation_basis in ('net_profit','revenue','other')),
  basis_description text,
  distributable_amount numeric(14,2) not null check (distributable_amount >= 0),
  employees_percent numeric(5,2) not null default 40 check (employees_percent between 0 and 100),
  investors_percent numeric(5,2) not null default 30 check (investors_percent between 0 and 100),
  partners_percent numeric(5,2) not null default 30 check (partners_percent between 0 and 100),
  employees_amount numeric(14,2) not null default 0,
  investors_amount numeric(14,2) not null default 0,
  partners_amount numeric(14,2) not null default 0,
  notes text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  constraint gain_percent_total check (employees_percent + investors_percent + partners_percent = 100)
);

create index if not exists products_name_idx on public.products (name);
create index if not exists sales_date_idx on public.sales (sale_date desc);
create index if not exists purchases_date_idx on public.purchases (purchase_date desc);
create index if not exists production_date_idx on public.production_batches (production_date desc);
create index if not exists stock_movements_product_idx on public.stock_movements (product_id, created_at desc);

-- RLS : lecture pour les utilisateurs actifs; écriture réservée aux administrateurs et gestionnaires.
alter table public.profiles enable row level security;
alter table public.products enable row level security;
alter table public.suppliers enable row level security;
alter table public.production_batches enable row level security;
alter table public.purchases enable row level security;
alter table public.purchase_items enable row level security;
alter table public.sales enable row level security;
alter table public.sale_items enable row level security;
alter table public.stock_movements enable row level security;
alter table public.employees enable row level security;
alter table public.partners enable row level security;
alter table public.investors enable row level security;
alter table public.gain_distributions enable row level security;

drop policy if exists "profile read self or managers" on public.profiles;
create policy "profile read self or managers" on public.profiles for select to authenticated
using (id = auth.uid() or public.has_any_role(array['admin','manager']));
drop policy if exists "profile update self or managers" on public.profiles;
drop policy if exists "managers update profiles" on public.profiles;
create policy "managers update profiles" on public.profiles for update to authenticated
using (public.has_any_role(array['admin','manager']))
with check (public.has_any_role(array['admin','manager']));

do $$
declare t text;
begin
  foreach t in array array['products','suppliers','production_batches','purchases','purchase_items','sales','sale_items','stock_movements','employees','partners','investors','gain_distributions'] loop
    execute format('drop policy if exists "staff read %1$s" on public.%1$I', t);
    execute format('create policy "staff read %1$s" on public.%1$I for select to authenticated using (public.has_any_role(array[''admin'',''manager'',''cashier'',''production'',''employee'']))', t);
    execute format('drop policy if exists "managers write %1$s" on public.%1$I', t);
    execute format('create policy "managers write %1$s" on public.%1$I for all to authenticated using (public.has_any_role(array[''admin'',''manager''])) with check (public.has_any_role(array[''admin'',''manager'']))', t);
  end loop;
end $$;

-- IMPORTANT : après exécution, promouvoir manuellement le premier compte en admin
-- depuis le SQL Editor : update public.profiles set role = 'admin' where id = '<UUID_AUTH_USER>';
