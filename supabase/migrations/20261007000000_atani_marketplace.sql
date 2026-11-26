create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  email text not null default '',
  phone text not null default '',
  avatar_url text not null default '',
  role text not null default 'buyer'
    check (role in ('buyer', 'seller', 'admin')),
  seller_status text not null default 'pending'
    check (seller_status in ('pending', 'approved', 'rejected')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.profiles(id) on delete cascade,
  farmer_name text not null,
  name text not null,
  price bigint not null check (price >= 0),
  unit text not null,
  category text not null,
  stock numeric not null default 0 check (stock >= 0),
  description text not null default '',
  image_url text not null default '',
  approval_status text not null default 'pending'
    check (approval_status in ('pending', 'approved', 'rejected')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.addresses (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  label text not null,
  recipient text not null,
  phone text not null,
  address text not null,
  detail text not null default '',
  is_primary boolean not null default false,
  created_at timestamptz not null default now()
);
create unique index if not exists addresses_one_primary_per_user
  on public.addresses(user_id) where is_primary;

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  order_number text not null unique,
  buyer_id uuid not null references public.profiles(id),
  status text not null default 'Diproses'
    check (status in ('Diproses', 'Dikirim', 'Selesai', 'Dibatalkan')),
  payment_method text not null,
  subtotal bigint not null check (subtotal >= 0),
  shipping_cost bigint not null default 0 check (shipping_cost >= 0),
  discount bigint not null default 0 check (discount >= 0),
  total bigint not null check (total >= 0),
  delivery_recipient text not null,
  delivery_phone text not null,
  delivery_address text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  product_name text not null,
  farmer_name text not null,
  unit text not null,
  image_url text not null default '',
  quantity numeric not null check (quantity > 0),
  unit_price bigint not null check (unit_price >= 0),
  created_at timestamptz not null default now()
);

create index if not exists products_public_catalog
  on public.products(approval_status, category, created_at desc);
create index if not exists products_by_seller
  on public.products(seller_id, created_at desc);
create index if not exists orders_by_buyer
  on public.orders(buyer_id, created_at desc);
create index if not exists order_items_by_order
  on public.order_items(order_id);

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, full_name, email, avatar_url)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'full_name', new.raw_user_meta_data ->> 'name', ''),
    coalesce(new.email, ''),
    coalesce(new.raw_user_meta_data ->> 'avatar_url', new.raw_user_meta_data ->> 'picture', '')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created_atani on auth.users;
create trigger on_auth_user_created_atani
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

create or replace function public.is_atani_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles
    where id = (select auth.uid()) and role = 'admin'
  );
$$;

create or replace function public.is_atani_order_seller(target_order uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.order_items oi
    join public.products p on p.id = oi.product_id
    where oi.order_id = target_order
      and p.seller_id = (select auth.uid())
  );
$$;

create or replace function public.request_seller_role()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.profiles
  set role = 'seller', seller_status = 'pending', updated_at = now()
  where id = (select auth.uid()) and role = 'buyer';
  if not found and not exists (
    select 1 from public.profiles
    where id = (select auth.uid()) and role = 'seller'
  ) then
    raise exception 'Profil tidak ditemukan atau tidak dapat didaftarkan sebagai penjual';
  end if;
end;
$$;

alter table public.profiles enable row level security;
alter table public.products enable row level security;
alter table public.addresses enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;

revoke all on public.profiles, public.products, public.addresses,
  public.orders, public.order_items from anon, authenticated;
grant select on public.profiles to authenticated;
grant update (full_name, phone, avatar_url) on public.profiles to authenticated;
grant select on public.products to anon;
grant select, insert, update, delete on public.products to authenticated;
grant select, insert, update, delete on public.addresses to authenticated;
grant select, insert, update (status) on public.orders to authenticated;
grant select, insert on public.order_items to authenticated;
grant execute on function public.is_atani_admin() to anon, authenticated;
grant execute on function public.is_atani_order_seller(uuid) to authenticated;
grant execute on function public.request_seller_role() to authenticated;

drop policy if exists profiles_read_own_or_admin on public.profiles;
create policy profiles_read_own_or_admin on public.profiles
  for select to authenticated
  using ((select auth.uid()) = id or (select public.is_atani_admin()));

drop policy if exists profiles_update_own on public.profiles;
create policy profiles_update_own on public.profiles
  for update to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

drop policy if exists products_read_approved_own_or_admin on public.products;
create policy products_read_approved_own_or_admin on public.products
  for select to anon, authenticated
  using (
    approval_status = 'approved'
    or seller_id = (select auth.uid())
    or (select public.is_atani_admin())
  );

drop policy if exists products_seller_submit_pending on public.products;
create policy products_seller_submit_pending on public.products
  for insert to authenticated
  with check (
    seller_id = (select auth.uid())
    and approval_status = 'pending'
    and exists (
      select 1 from public.profiles
      where id = (select auth.uid())
        and role = 'seller'
    )
  );

drop policy if exists products_admin_review on public.products;
create policy products_admin_review on public.products
  for update to authenticated
  using ((select public.is_atani_admin()))
  with check ((select public.is_atani_admin()));

drop policy if exists products_seller_delete_own_pending on public.products;
create policy products_seller_delete_own_pending on public.products
  for delete to authenticated
  using (seller_id = (select auth.uid()) and approval_status = 'pending');

drop policy if exists addresses_manage_own on public.addresses;
create policy addresses_manage_own on public.addresses
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

drop policy if exists orders_read_buyer_or_admin on public.orders;
create policy orders_read_buyer_or_admin on public.orders
  for select to authenticated
  using (
    buyer_id = (select auth.uid())
    or (select public.is_atani_admin())
    or (select public.is_atani_order_seller(public.orders.id))
  );

drop policy if exists orders_create_for_self on public.orders;
create policy orders_create_for_self on public.orders
  for insert to authenticated
  with check (buyer_id = (select auth.uid()));

drop policy if exists orders_update_seller_or_admin on public.orders;
create policy orders_update_seller_or_admin on public.orders
  for update to authenticated
  using (
    (select public.is_atani_admin())
    or (select public.is_atani_order_seller(public.orders.id))
  )
  with check (
    (select public.is_atani_admin())
    or (select public.is_atani_order_seller(public.orders.id))
  );

drop policy if exists order_items_read_buyer_seller_or_admin on public.order_items;
create policy order_items_read_buyer_seller_or_admin on public.order_items
  for select to authenticated
  using (
    exists (
      select 1 from public.orders o
      where o.id = order_id and o.buyer_id = (select auth.uid())
    )
    or exists (
      select 1 from public.products p
      where p.id = product_id and p.seller_id = (select auth.uid())
    )
    or (select public.is_atani_admin())
  );

drop policy if exists order_items_create_for_buyer on public.order_items;
create policy order_items_create_for_buyer on public.order_items
  for insert to authenticated
  with check (
    exists (
      select 1 from public.orders o
      where o.id = order_id and o.buyer_id = (select auth.uid())
    )
  );

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('product-images', 'product-images', true, 6291456,
        array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

drop policy if exists product_images_public_read on storage.objects;
create policy product_images_public_read on storage.objects
  for select to anon, authenticated
  using (bucket_id = 'product-images');

drop policy if exists product_images_owner_upload on storage.objects;
create policy product_images_owner_upload on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'product-images'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists product_images_owner_update on storage.objects;
create policy product_images_owner_update on storage.objects
  for update to authenticated
  using (
    bucket_id = 'product-images'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  )
  with check (
    bucket_id = 'product-images'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists product_images_owner_delete on storage.objects;
create policy product_images_owner_delete on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'product-images'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

