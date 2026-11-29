-- Marketplace upgrade migration
-- Run after supabase_schema.sql in Supabase SQL Editor.
-- Adds an atomic order-placement RPC and a seller_products view.

create or replace view public.seller_products
with (security_invoker = true) as
select p.*, sp.shop_name
from public.products p
left join public.seller_profiles sp on sp.user_id = p.seller_id;

create or replace function public.place_marketplace_order(
  p_items jsonb,
  p_shipping_name text,
  p_shipping_address text
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_user uuid := auth.uid();
  v_order_id uuid;
  v_item jsonb;
  v_product public.products%rowtype;
  v_qty integer;
  v_total numeric(12,2) := 0;
begin
  if v_user is null then
    raise exception 'You must sign in before placing an order';
  end if;
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'Your basket is empty';
  end if;
  if coalesce(trim(p_shipping_name), '') = '' or coalesce(trim(p_shipping_address), '') = '' then
    raise exception 'Delivery name and address are required';
  end if;

  -- Lock products and validate all requested quantities before creating anything.
  for v_item in select value from jsonb_array_elements(p_items)
  loop
    v_qty := (v_item->>'quantity')::integer;
    if v_qty < 1 then raise exception 'Invalid item quantity'; end if;
    select * into v_product
      from public.products
      where id = (v_item->>'product_id')::uuid and is_active = true
      for update;
    if not found then raise exception 'A product is unavailable'; end if;
    if v_product.stock < v_qty then
      raise exception 'Insufficient stock for %', v_product.name;
    end if;
    v_total := v_total + (v_product.price * v_qty);
  end loop;

  insert into public.orders(user_id, total, status, shipping_name, shipping_address)
  values(v_user, v_total, 'pending', trim(p_shipping_name), trim(p_shipping_address))
  returning id into v_order_id;

  for v_item in select value from jsonb_array_elements(p_items)
  loop
    v_qty := (v_item->>'quantity')::integer;
    select * into v_product
      from public.products
      where id = (v_item->>'product_id')::uuid and is_active = true
      for update;
    if not found or v_product.stock < v_qty then
      raise exception 'Product availability changed. Please refresh your basket.';
    end if;
    insert into public.order_items(order_id, product_id, product_name, unit_price, quantity)
    values(v_order_id, v_product.id, v_product.name, v_product.price, v_qty);
    update public.products set stock = stock - v_qty, updated_at = now()
      where id = v_product.id;
  end loop;

  return v_order_id;
end;
$$;

revoke all on function public.place_marketplace_order(jsonb,text,text) from public;
grant execute on function public.place_marketplace_order(jsonb,text,text) to authenticated;
