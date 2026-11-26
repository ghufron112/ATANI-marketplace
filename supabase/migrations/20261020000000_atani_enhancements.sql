-- Migration: ATANI Marketplace Enhancements
-- 1. Tambah kolom payment_proof_url dan notes ke tabel orders
alter table public.orders 
  add column if not exists payment_proof_url text default '',
  add column if not exists notes text default '';

-- 2. Fungsi pemotongan stok otomatis yang aman (mencegah over-selling / stok minus)
create or replace function public.decrement_product_stock(
  p_product_id uuid,
  p_quantity numeric
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_current_stock numeric;
begin
  select stock into v_current_stock
  from public.products
  where id = p_product_id
  for update;

  if not found then
    return false;
  end if;

  if v_current_stock < p_quantity then
    raise exception 'Stok produk tidak mencukupi (sisa: %, diminta: %)', v_current_stock, p_quantity;
  end if;

  update public.products
  set stock = stock - p_quantity,
      updated_at = now()
  where id = p_product_id;

  return true;
end;
$$;

grant execute on function public.decrement_product_stock(uuid, numeric) to authenticated;

-- 3. Izinkan pembeli mengunggah bukti bayar pada pesanannya sendiri
grant update (payment_proof_url, notes) on public.orders to authenticated;

drop policy if exists orders_buyer_upload_payment_proof on public.orders;
create policy orders_buyer_upload_payment_proof on public.orders
  for update to authenticated
  using (buyer_id = (select auth.uid()))
  with check (buyer_id = (select auth.uid()));
