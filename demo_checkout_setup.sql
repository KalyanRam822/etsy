-- Demo checkout repair migration
-- Run this entire file in Supabase Dashboard > SQL Editor > New query.
-- Built-in demo products are preview catalogue items, not rows in public.products.
-- Their order_items.product_id is NULL; product_name and unit_price are saved as a snapshot.

create or replace function public.place_demo_marketplace_order(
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
  v_product_id text;
  v_product_name text;
  v_price numeric(12,2);
  v_qty integer;
  v_total numeric(12,2) := 0;
begin
  if v_user is null then
    raise exception 'Please sign in before checkout';
  end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'Your basket is empty';
  end if;
  if coalesce(trim(p_shipping_name),'') = '' or coalesce(trim(p_shipping_address),'') = '' then
    raise exception 'Delivery name and address are required';
  end if;

  -- Validate every item and calculate the total on the server.
  for v_item in select value from jsonb_array_elements(p_items)
  loop
    v_product_id := v_item->>'product_id';
    v_qty := (v_item->>'quantity')::integer;
    if v_qty is null or v_qty < 1 or v_qty > 20 then
      raise exception 'Quantity must be between 1 and 20';
    end if;

    select x.name, x.price
      into v_product_name, v_price
      from (values
      ('demo-1','Speckled Stoneware Teapot',799.00),
      ('demo-2','Handwoven Linen Tote',1199.00),
      ('demo-3','Botanical Candle Set',699.00),
      ('demo-4','Hammered Gold Earrings',999.00),
      ('demo-5','Wildflower Art Print',499.00),
      ('demo-6','Ceramic Breakfast Bowl',599.00),
      ('demo-7','Knitted Wool Scarf',1299.00),
      ('demo-8','Personalised Gift Box',1599.00),
      ('demo-9','Hand-painted Ceramic Mug',399.00),
      ('demo-10','Macrame Wall Hanging',1499.00),
      ('demo-11','Beaded Bracelet Set',349.00),
      ('demo-12','Minimalist Silver Pendant',1799.00),
      ('demo-13','Hand-painted Flower Vase',899.00),
      ('demo-14','Crochet Plush Toy',799.00),
      ('demo-15','Personalised Name Keychain',199.00),
      ('demo-16','Watercolour Landscape Print',599.00),
      ('demo-17','Hand-stitched Leather Wallet',1999.00),
      ('demo-18','Knitted Beanie Hat',699.00),
      ('demo-19','Soy Wax Lavender Candle',499.00),
      ('demo-20','Pressed Flower Bookmark',149.00),
      ('demo-21','Wooden Desk Organiser',1299.00),
      ('demo-22','Embroidered Cotton Cushion',1599.00),
      ('demo-23','Artisan Gift Hamper',2499.00),
      ('demo-24','Handmade Clay Earrings',499.00)
      ) as x(id,name,price)
      where x.id = v_product_id;

    if v_product_name is null then
      raise exception 'Unknown preview product: %', v_product_id;
    end if;
    v_total := v_total + v_price * v_qty;
  end loop;

  insert into public.orders(user_id,total,status,shipping_name,shipping_address)
  values(v_user,v_total,'pending',trim(p_shipping_name),trim(p_shipping_address))
  returning id into v_order_id;

  for v_item in select value from jsonb_array_elements(p_items)
  loop
    v_product_id := v_item->>'product_id';
    v_qty := (v_item->>'quantity')::integer;

    select x.name, x.price
      into v_product_name, v_price
      from (values
      ('demo-1','Speckled Stoneware Teapot',799.00),
      ('demo-2','Handwoven Linen Tote',1199.00),
      ('demo-3','Botanical Candle Set',699.00),
      ('demo-4','Hammered Gold Earrings',999.00),
      ('demo-5','Wildflower Art Print',499.00),
      ('demo-6','Ceramic Breakfast Bowl',599.00),
      ('demo-7','Knitted Wool Scarf',1299.00),
      ('demo-8','Personalised Gift Box',1599.00),
      ('demo-9','Hand-painted Ceramic Mug',399.00),
      ('demo-10','Macrame Wall Hanging',1499.00),
      ('demo-11','Beaded Bracelet Set',349.00),
      ('demo-12','Minimalist Silver Pendant',1799.00),
      ('demo-13','Hand-painted Flower Vase',899.00),
      ('demo-14','Crochet Plush Toy',799.00),
      ('demo-15','Personalised Name Keychain',199.00),
      ('demo-16','Watercolour Landscape Print',599.00),
      ('demo-17','Hand-stitched Leather Wallet',1999.00),
      ('demo-18','Knitted Beanie Hat',699.00),
      ('demo-19','Soy Wax Lavender Candle',499.00),
      ('demo-20','Pressed Flower Bookmark',149.00),
      ('demo-21','Wooden Desk Organiser',1299.00),
      ('demo-22','Embroidered Cotton Cushion',1599.00),
      ('demo-23','Artisan Gift Hamper',2499.00),
      ('demo-24','Handmade Clay Earrings',499.00)
      ) as x(id,name,price)
      where x.id = v_product_id;

    insert into public.order_items(order_id,product_id,product_name,unit_price,quantity)
    values(v_order_id,null,v_product_name,v_price,v_qty);
  end loop;

  return v_order_id;
end;
$$;

revoke all on function public.place_demo_marketplace_order(jsonb,text,text) from public;
grant execute on function public.place_demo_marketplace_order(jsonb,text,text) to authenticated;
