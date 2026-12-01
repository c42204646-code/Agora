-- MercadosYA: initial schema, for a NEW independent Supabase project only.
-- Apply as a single migration on an empty database. No demonstration records.
begin;
create table public.markets (
 id uuid primary key default gen_random_uuid(), name text not null check(length(trim(name))>0),
 city text not null, address text not null, latitude numeric(9,6) not null check(latitude between -90 and 90),
 longitude numeric(9,6) not null check(longitude between -180 and 180), description text not null default '',
 photo_url text, published boolean not null default false, created_at timestamptz not null default now()
);
create table public.market_members (
 market_id uuid not null references public.markets(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade, primary key(market_id,user_id)
);
create table public.stores (
 id uuid primary key default gen_random_uuid(), market_id uuid not null references public.markets(id),
 name text not null check(length(trim(name))>0), local_number text not null, floor integer not null default 1,
 category text not null, description text not null default '', whatsapp text check(whatsapp is null or whatsapp ~ '^[1-9][0-9]{7,14}$'),
 photo_url text, panorama_url text, verified boolean not null default false, published boolean not null default false,
 created_at timestamptz not null default now(), unique(id,market_id), unique(market_id,floor,local_number)
);
create table public.store_members (
 store_id uuid not null references public.stores(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade, primary key(store_id,user_id)
);
create table public.products (
 id uuid primary key default gen_random_uuid(), store_id uuid not null references public.stores(id),
 name text not null check(length(trim(name))>0), description text not null,
 category text not null, brand text, material text, condition text not null default 'Nuevo',
 price_usd numeric(12,2) not null check(price_usd>=0), old_price_usd numeric(12,2) check(old_price_usd>=0),
 image_urls text[] not null check(cardinality(image_urls)>=2 and array_position(image_urls,null) is null and image_urls[1]<>image_urls[2]),
 colors text[] not null default '{}', sizes text[] not null default '{}', stock integer not null default 0 check(stock>=0),
 published boolean not null default false, updated_at timestamptz not null default now()
);
create table public.subscriptions (
 id uuid primary key default gen_random_uuid(), store_id uuid not null references public.stores(id),
 modality text not null check(modality in ('autogestion','asistida','colectiva')),
 starts_on date not null, ends_on date not null check(ends_on>starts_on),
 fee_usd numeric(12,2) not null default 10 check(fee_usd>=0),
 status text not null default 'pending' check(status in ('pending','paid','cancelled','expired')),
 payment_reference text, paid_at timestamptz, created_at timestamptz not null default now()
);
create table public.market_floors (
 id uuid primary key default gen_random_uuid(), market_id uuid not null references public.markets(id),
 floor_number integer not null, name text not null, plan_url text, verified boolean not null default false,
 unique(market_id,floor_number), unique(id,market_id)
);
create table public.route_nodes (
 id uuid primary key default gen_random_uuid(), market_id uuid not null references public.markets(id),
 floor_id uuid not null, label text not null, kind text not null check(kind in ('entry','junction','stairs','elevator','store','service','qr')),
 x numeric not null check(x between 0 and 1), y numeric not null check(y between 0 and 1),
 store_id uuid, qr_token uuid not null unique default gen_random_uuid(), active boolean not null default false,
 unique(id,market_id),
 foreign key(floor_id,market_id) references public.market_floors(id,market_id),
 foreign key(store_id,market_id) references public.stores(id,market_id)
);
create table public.route_edges (
 id uuid primary key default gen_random_uuid(), market_id uuid not null references public.markets(id),
 from_node uuid not null, to_node uuid not null, distance_m numeric not null check(distance_m>0),
 accessible boolean not null default false, active boolean not null default false,
 foreign key(from_node,market_id) references public.route_nodes(id,market_id),
 foreign key(to_node,market_id) references public.route_nodes(id,market_id),
 check(from_node<>to_node), unique(market_id,from_node,to_node)
);
create index on public.stores(market_id); create index on public.products(store_id); create index on public.subscriptions(store_id); create index on public.route_nodes(market_id); create index on public.route_edges(market_id);
create index on public.market_members(user_id); create index on public.store_members(user_id);
-- Superadmin is assigned ONLY by trusted administrator via app_metadata.
-- Never trust user_metadata or a client-provided role. Refresh tokens after role changes.
-- Membership rows are readable by their owner but writable only by superadmin.
do $$ declare t text; begin
 foreach t in array array['markets','market_members','stores','store_members','products','subscriptions','market_floors','route_nodes','route_edges'] loop
 execute format('alter table public.%I enable row level security',t);
 execute format('revoke all on public.%I from anon, authenticated',t);
 execute format('grant select,insert,update,delete on public.%I to authenticated',t);
 execute format('create policy superadmin_all on public.%I for all to authenticated using ((select auth.jwt()->''app_metadata''->>''role'') = ''superadmin'') with check ((select auth.jwt()->''app_metadata''->>''role'') = ''superadmin'')',t);
 end loop;
end $$;
grant select on public.markets,public.stores,public.products,public.market_floors,public.route_nodes,public.route_edges to anon;
create policy own_market_membership on public.market_members for select to authenticated using(user_id=(select auth.uid()));
create policy own_store_membership on public.store_members for select to authenticated using(user_id=(select auth.uid()));
create policy public_markets on public.markets for select to anon,authenticated using(published);
create policy manager_markets on public.markets for select to authenticated using(exists(select 1 from public.market_members mm where mm.market_id=markets.id and mm.user_id=(select auth.uid())));
create policy public_stores on public.stores for select to anon,authenticated using(published and verified and exists(select 1 from public.markets m where m.id=stores.market_id and m.published));
create policy assigned_stores on public.stores for select to authenticated using(exists(select 1 from public.market_members mm where mm.market_id=stores.market_id and mm.user_id=(select auth.uid())) or exists(select 1 from public.store_members sm where sm.store_id=stores.id and sm.user_id=(select auth.uid())));
-- Restrict store editing/verification to superadmin for initial release; merchant catalog writes below.
create policy public_products on public.products for select to anon,authenticated using(published and exists(select 1 from public.stores s join public.markets m on m.id=s.market_id where s.id=products.store_id and s.published and s.verified and m.published));
create policy merchant_products on public.products for all to authenticated using(exists(select 1 from public.store_members sm where sm.store_id=products.store_id and sm.user_id=(select auth.uid()))) with check(exists(select 1 from public.store_members sm where sm.store_id=products.store_id and sm.user_id=(select auth.uid())));
create policy manager_products on public.products for select to authenticated using(exists(select 1 from public.stores s join public.market_members mm on mm.market_id=s.market_id where s.id=products.store_id and mm.user_id=(select auth.uid())));
create policy own_subscriptions on public.subscriptions for select to authenticated using(exists(select 1 from public.store_members sm where sm.store_id=subscriptions.store_id and sm.user_id=(select auth.uid())));
create policy public_floors on public.market_floors for select to anon,authenticated using(verified and exists(select 1 from public.markets m where m.id=market_floors.market_id and m.published));
create policy manager_floors on public.market_floors for select to authenticated using(exists(select 1 from public.market_members mm where mm.market_id=market_floors.market_id and mm.user_id=(select auth.uid())));
create policy public_nodes on public.route_nodes for select to anon,authenticated using(active and exists(select 1 from public.market_floors f join public.markets m on m.id=f.market_id where f.id=route_nodes.floor_id and f.verified and m.published));
create policy manager_nodes on public.route_nodes for select to authenticated using(exists(select 1 from public.market_members mm where mm.market_id=route_nodes.market_id and mm.user_id=(select auth.uid())));
create policy public_edges on public.route_edges for select to anon,authenticated using(active and exists(select 1 from public.route_nodes n join public.market_floors f on f.id=n.floor_id join public.markets m on m.id=n.market_id where n.id=route_edges.from_node and n.active and f.verified and m.published) and exists(select 1 from public.route_nodes n join public.market_floors f on f.id=n.floor_id join public.markets m on m.id=n.market_id where n.id=route_edges.to_node and n.active and f.verified and m.published));
create policy manager_edges on public.route_edges for select to authenticated using(exists(select 1 from public.market_members mm where mm.market_id=route_edges.market_id and mm.user_id=(select auth.uid())));
-- Subscription writes, verification, membership changes, floor plans and QR publication are reserved for superadmin in phase 1.
-- A separate server-side trusted workflow is needed to publish approved catalogs and process payments.
commit;
