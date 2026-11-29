-- Craftify handmade marketplace schema
-- Run this entire script in Supabase Dashboard > SQL Editor > New query.
-- Uses Supabase Auth. Do not expose secret/service_role keys in the browser.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  username text unique,
  bio text not null default '',
  avatar_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.seller_profiles (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references auth.users(id) on delete cascade,
  shop_name text not null,
  shop_description text not null default '',
  location text,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 2 and 120),
  description text not null default '',
  price numeric(12,2) not null check (price > 0),
  category text not null default 'Handmade',
  image_url text,
  stock integer not null default 0 check (stock >= 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists products_active_created_idx on public.products(is_active, created_at desc);
create index if not exists products_seller_idx on public.products(seller_id);

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete restrict,
  status text not null default 'pending' check (status in ('pending','confirmed','processing','shipped','delivered','cancelled')),
  total numeric(12,2) not null check (total >= 0),
  shipping_name text,
  shipping_address text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists orders_user_created_idx on public.orders(user_id, created_at desc);

create table if not exists public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  product_name text not null,
  unit_price numeric(12,2) not null check (unit_price >= 0),
  quantity integer not null check (quantity > 0),
  created_at timestamptz not null default now()
);
create index if not exists order_items_order_idx on public.order_items(order_id);

create table if not exists public.reviews (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  rating integer not null check (rating between 1 and 5),
  comment text not null default '',
  created_at timestamptz not null default now(),
  unique(product_id, user_id)
);

-- Create a profile automatically after a successful Auth sign-up.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, full_name)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'full_name', ''))
  on conflict (id) do nothing;
  return new;
end;
$$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute procedure public.handle_new_user();

alter table public.profiles enable row level security;
alter table public.seller_profiles enable row level security;
alter table public.products enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.reviews enable row level security;

-- Profiles: public display, owner-only changes.
drop policy if exists "Profiles are viewable by everyone" on public.profiles;
create policy "Profiles are viewable by everyone" on public.profiles for select using (true);
drop policy if exists "Users insert own profile" on public.profiles;
create policy "Users insert own profile" on public.profiles for insert to authenticated with check (auth.uid() = id);
drop policy if exists "Users update own profile" on public.profiles;
create policy "Users update own profile" on public.profiles for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);

-- Seller shop records: public read; owner writes.
drop policy if exists "Active shops are public" on public.seller_profiles;
create policy "Active shops are public" on public.seller_profiles for select using (is_active = true or auth.uid() = user_id);
drop policy if exists "Sellers create own shop" on public.seller_profiles;
create policy "Sellers create own shop" on public.seller_profiles for insert to authenticated with check (auth.uid() = user_id);
drop policy if exists "Sellers update own shop" on public.seller_profiles;
create policy "Sellers update own shop" on public.seller_profiles for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- Products: active products are public; each seller controls their own listings.
drop policy if exists "Active products are public" on public.products;
create policy "Active products are public" on public.products for select using (is_active = true or auth.uid() = seller_id);
drop policy if exists "Sellers create products" on public.products;
create policy "Sellers create products" on public.products for insert to authenticated with check (auth.uid() = seller_id);
drop policy if exists "Sellers update own products" on public.products;
create policy "Sellers update own products" on public.products for update to authenticated using (auth.uid() = seller_id) with check (auth.uid() = seller_id);
drop policy if exists "Sellers delete own products" on public.products;
create policy "Sellers delete own products" on public.products for delete to authenticated using (auth.uid() = seller_id);

-- Orders and order lines: buyers can only access their own records.
drop policy if exists "Buyers read own orders" on public.orders;
create policy "Buyers read own orders" on public.orders for select to authenticated using (auth.uid() = user_id);
drop policy if exists "Buyers create own orders" on public.orders;
create policy "Buyers create own orders" on public.orders for insert to authenticated with check (auth.uid() = user_id);
drop policy if exists "Buyers read own order items" on public.order_items;
create policy "Buyers read own order items" on public.order_items for select to authenticated using (exists (select 1 from public.orders o where o.id = order_id and o.user_id = auth.uid()));
drop policy if exists "Buyers add items to own orders" on public.order_items;
create policy "Buyers add items to own orders" on public.order_items for insert to authenticated with check (exists (select 1 from public.orders o where o.id = order_id and o.user_id = auth.uid()));

-- Reviews: public read, authenticated author can create/update/delete own review.
drop policy if exists "Reviews are public" on public.reviews;
create policy "Reviews are public" on public.reviews for select using (true);
drop policy if exists "Users create own reviews" on public.reviews;
create policy "Users create own reviews" on public.reviews for insert to authenticated with check (auth.uid() = user_id);
drop policy if exists "Users update own reviews" on public.reviews;
create policy "Users update own reviews" on public.reviews for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "Users delete own reviews" on public.reviews;
create policy "Users delete own reviews" on public.reviews for delete to authenticated using (auth.uid() = user_id);

-- Seed products are optional and visible as local demo cards until real products are added.
