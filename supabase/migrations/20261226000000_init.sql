-- Dallal — initial schema (DESIGN.md sections 7, 9–12).
--
-- Security model:
--   * RLS is enabled on every table; with no matching policy access is denied.
--   * Clients never write state transitions directly: accepting offers,
--     completing deals, bids, unlocks and contact reveal go through
--     SECURITY DEFINER functions that check the caller (auth.uid()).
--   * Phone numbers live only in auth.users and are returned by
--     get_contact() once the contact gate is open. They are never in a
--     table the API exposes.
--   * Free text (requests, listings, offers, messages, reviews) is masked
--     for contact details by triggers, whatever the client sent.
--   * Payments and unlocks are written only by the payment webhook running
--     with the service role (private.confirm_unlock).
--   * The `private` schema is not exposed through the API.
--
-- STATUS: written 2026-12-26, not yet run against a database. Apply with
-- `supabase db reset` on a local stack and run the checks at the end of
-- this file before using it anywhere real.

create extension if not exists pgcrypto;

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

-- ---------------------------------------------------------------- enums

create type public.sector as enum
  ('cars', 'real_estate', 'investment', 'b2b', 'buy_for_me', 'equipment', 'agriculture');
create type public.user_role as enum ('buyer', 'seller', 'agent', 'admin');
create type public.verification as enum
  ('identity', 'commercial_register', 'fal_license', 'maroof');
create type public.request_status as enum ('open', 'matched', 'completed', 'cancelled', 'expired');
create type public.listing_status as enum ('active', 'sold', 'removed');
create type public.bid_status as enum ('pending', 'accepted', 'rejected', 'countered');

-- ---------------------------------------------------------------- tables

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null check (char_length(display_name) between 2 and 60),
  city text not null default 'نجران',
  role public.user_role not null default 'buyer',
  verifications public.verification[] not null default '{}',
  subscribed_until timestamptz,
  created_at timestamptz not null default now()
);

-- Sector rules: unlock fee (halalas) and the verification a seller needs.
create table public.sector_rules (
  sector public.sector primary key,
  unlock_fee_halalas int not null check (unlock_fee_halalas >= 0),
  required_verifications public.verification[] not null default '{}',
  listings_enabled boolean not null default false
);

insert into public.sector_rules values
  ('cars',        1000, '{identity}',             false),
  ('real_estate', 1500, '{identity,fal_license}', false),
  ('investment',  1500, '{identity}',             false),
  ('b2b',         1000, '{}',                     false),
  ('buy_for_me',   500, '{}',                     false),
  ('equipment',    500, '{}',                     true),
  ('agriculture',  500, '{}',                     true);

create table public.requests (
  id uuid primary key default gen_random_uuid(),
  buyer_id uuid not null references public.profiles (id) on delete cascade,
  sector public.sector not null,
  title text not null check (char_length(title) between 3 and 120),
  specs text not null check (char_length(specs) <= 2000),
  budget_min int not null check (budget_min >= 0),
  budget_max int not null check (budget_max >= budget_min),
  city text not null,
  is_group boolean not null default false,
  status public.request_status not null default 'open',
  accepted_offer_id uuid,
  created_at timestamptz not null default now(),
  matched_at timestamptz,
  completed_at timestamptz,
  expires_at timestamptz not null default now() + interval '14 days'
);

create table public.offers (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.requests (id) on delete cascade,
  seller_id uuid not null references public.profiles (id) on delete cascade,
  price int not null check (price > 0),
  notes text not null default '' check (char_length(notes) <= 1000),
  created_at timestamptz not null default now(),
  unique (request_id, seller_id)
);

alter table public.requests
  add constraint requests_accepted_offer_fk
  foreign key (accepted_offer_id) references public.offers (id);

create table public.listings (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.profiles (id) on delete cascade,
  sector public.sector not null,
  title text not null check (char_length(title) between 3 and 120),
  specs text not null check (char_length(specs) <= 2000),
  price int not null check (price > 0),
  negotiable boolean not null default true,
  city text not null,
  status public.listing_status not null default 'active',
  boosted_until timestamptz,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '30 days'
);

create table public.bids (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.listings (id) on delete cascade,
  buyer_id uuid not null references public.profiles (id) on delete cascade,
  amount int not null check (amount > 0),
  round int not null check (round between 1 and 3),
  status public.bid_status not null default 'pending',
  counter_amount int check (counter_amount > 0),
  created_at timestamptz not null default now(),
  unique (listing_id, buyer_id, round)
);

create table public.messages (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.requests (id) on delete cascade,
  sender_id uuid not null references public.profiles (id) on delete cascade,
  body text not null check (char_length(body) between 1 and 2000),
  flagged boolean not null default false,
  flag_kinds text[] not null default '{}',
  created_at timestamptz not null default now()
);

create table public.reviews (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.requests (id) on delete cascade,
  reviewer_id uuid not null references public.profiles (id) on delete cascade,
  seller_id uuid not null references public.profiles (id) on delete cascade,
  quality smallint not null check (quality between 1 and 5),
  accuracy smallint not null check (accuracy between 1 and 5),
  punctuality smallint not null check (punctuality between 1 and 5),
  conduct smallint not null check (conduct between 1 and 5),
  comment text not null default '' check (char_length(comment) <= 1000),
  seller_reply text check (char_length(seller_reply) <= 1000),
  hidden boolean not null default false,
  created_at timestamptz not null default now(),
  unique (request_id, reviewer_id)
);

-- Written only by the payment webhook (service role).
create table public.payments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id),
  kind text not null check (kind in ('unlock', 'subscription', 'boost', 'inspection')),
  amount_halalas int not null check (amount_halalas > 0),
  gateway text not null,
  gateway_ref text not null unique,
  idempotency_key text not null unique,
  status text not null check (status in ('paid', 'refunded', 'failed')),
  created_at timestamptz not null default now()
);

create table public.contact_unlocks (
  request_id uuid not null references public.requests (id) on delete cascade,
  seller_id uuid not null references public.profiles (id) on delete cascade,
  payment_id uuid not null references public.payments (id),
  unlocked_at timestamptz not null default now(),
  primary key (request_id, seller_id)
);

create table public.violations (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  kind text not null,
  created_at timestamptz not null default now()
);

create table private.audit_log (
  id bigint generated always as identity primary key,
  actor uuid,
  action text not null,
  target uuid,
  at timestamptz not null default now()
);

create index on public.requests (status, sector, city);
create index on public.offers (request_id);
create index on public.listings (status, sector, expires_at);
create index on public.messages (request_id, created_at);
create index on public.reviews (seller_id);
create index on public.violations (user_id, created_at);

-- ------------------------------------------------------- contact masking

create or replace function private.token_digits(tok text)
returns text
language plpgsql immutable
set search_path = ''
as $$
declare
  digits text := regexp_replace(tok, '\D', '', 'g');
  word text;
  result text;
begin
  if digits <> '' then
    return digits;
  end if;
  word := lower(regexp_replace(tok, '[.,:;!?؟،؛()"«»_/\\-]', '', 'g'));
  select v into result from (values
    ('صفر','0'),('زيرو','0'),('zero','0'),
    ('واحد','1'),('one','1'),
    ('اثنين','2'),('اثنان','2'),('اتنين','2'),('two','2'),
    ('ثلاث','3'),('ثلاثة','3'),('ثلاثه','3'),('تلاتة','3'),('three','3'),
    ('اربع','4'),('أربع','4'),('اربعة','4'),('أربعة','4'),('اربعه','4'),('four','4'),
    ('خمس','5'),('خمسة','5'),('خمسه','5'),('five','5'),
    ('ست','6'),('ستة','6'),('سته','6'),('six','6'),
    ('سبع','7'),('سبعة','7'),('سبعه','7'),('seven','7'),
    ('ثمان','8'),('ثمانية','8'),('ثمانيه','8'),('تمانية','8'),('eight','8'),
    ('تسع','9'),('تسعة','9'),('تسعه','9'),('nine','9')
  ) as w(k, v)
  where k = word or (word like 'و%' and k = substr(word, 2))
  limit 1;
  return result;
end;
$$;

-- Same rules as lib/core/contact_filter.dart.
create or replace function private.mask_contacts(input text, out masked text, out kinds text[])
language plpgsql immutable
set search_path = ''
as $$
declare
  t text := translate(input, '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹', '01234567890123456789');
  re_email constant text := '[[:alnum:]_.+-]+@[[:alnum:]_-]+\.[[:alnum:]_.]+';
  re_link constant text :=
    '(https?://|www\.)\S+|(wa\.me|t\.me|snapchat\.com|instagram\.com)/\S*|[[:alnum:]_-]+\.(com|net|org|sa|me|io|ly)(\M\S*)';
  re_handle constant text :=
    '(واتس\S*|whats\S*|تيليجرام|تلجرام|تلقرام|telegram|سناب\S*|snap\S*|انستا\S*|insta\S*)(\s*[:：]?\s*)(\S+)';
  re_at constant text := '@[A-Za-z0-9_.]{3,}';
  toks text[];
  out_toks text[] := '{}';
  n int;
  i int := 1;
  j int;
  d text;
  joined text;
  phone_found boolean := false;
begin
  kinds := '{}';
  if t ~* re_email then kinds := kinds || 'email'; t := regexp_replace(t, re_email, '•••', 'gi'); end if;
  if t ~* re_link then kinds := kinds || 'link'; t := regexp_replace(t, re_link, '•••', 'gi'); end if;
  if t ~* re_handle then kinds := kinds || 'handle'; t := regexp_replace(t, re_handle, '\1\2•••', 'gi'); end if;
  if t ~ re_at then
    if not ('handle' = any (kinds)) then kinds := kinds || 'handle'; end if;
    t := regexp_replace(t, re_at, '•••', 'g');
  end if;

  -- Phones: join consecutive tokens that carry digits or spoken digits.
  toks := regexp_split_to_array(btrim(t), '\s+');
  n := coalesce(array_length(toks, 1), 0);
  while i <= n loop
    d := private.token_digits(toks[i]);
    if d is null then
      out_toks := out_toks || toks[i];
      i := i + 1;
      continue;
    end if;
    j := i;
    joined := '';
    while j <= n loop
      d := private.token_digits(toks[j]);
      exit when d is null;
      joined := joined || d;
      j := j + 1;
    end loop;
    if joined ~ '(966|0)?5[0-9]{8}|01[0-9]{8}' then
      out_toks := out_toks || '•••'::text;
      phone_found := true;
    else
      out_toks := out_toks || toks[i:j - 1];
    end if;
    i := j;
  end loop;

  if phone_found then
    kinds := kinds || 'phone';
    masked := array_to_string(out_toks, ' ');
  else
    masked := t;
  end if;
end;
$$;

create or replace function private.mask_text_columns()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  case tg_table_name
    when 'requests' then
      new.title := (private.mask_contacts(new.title)).masked;
      new.specs := (private.mask_contacts(new.specs)).masked;
    when 'listings' then
      new.title := (private.mask_contacts(new.title)).masked;
      new.specs := (private.mask_contacts(new.specs)).masked;
    when 'offers' then
      new.notes := (private.mask_contacts(new.notes)).masked;
    when 'reviews' then
      new.comment := (private.mask_contacts(new.comment)).masked;
      if new.seller_reply is not null then
        new.seller_reply := (private.mask_contacts(new.seller_reply)).masked;
      end if;
  end case;
  return new;
end;
$$;

create trigger mask_requests before insert or update of title, specs on public.requests
  for each row execute function private.mask_text_columns();
create trigger mask_listings before insert or update of title, specs on public.listings
  for each row execute function private.mask_text_columns();
create trigger mask_offers before insert or update of notes on public.offers
  for each row execute function private.mask_text_columns();
create trigger mask_reviews before insert or update of comment, seller_reply on public.reviews
  for each row execute function private.mask_text_columns();

create or replace function private.mask_message()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  r record;
begin
  r := private.mask_contacts(new.body);
  new.body := r.masked;
  new.flag_kinds := r.kinds;
  new.flagged := cardinality(r.kinds) > 0;
  return new;
end;
$$;

create or replace function private.record_violation()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.violations (user_id, kind) values (new.sender_id, 'contact_share');
  return null;
end;
$$;

create trigger mask_message before insert on public.messages
  for each row execute function private.mask_message();
create trigger message_violation after insert on public.messages
  for each row when (new.flagged) execute function private.record_violation();

-- ------------------------------------------------------------- helpers

create or replace function private.audit(p_action text, p_target uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into private.audit_log (actor, action, target) values (auth.uid(), p_action, p_target);
$$;

-- Violations in the last 90 days; same thresholds as sanctionFor() in Dart.
create or replace function private.sanction(p_user uuid)
returns text
language sql stable
security definer
set search_path = ''
as $$
  select case
    when n = 0 then 'none'
    when n <= 2 then 'warning'
    when n <= 4 then 'demoted'
    when n <= 7 then 'suspended'
    else 'banned'
  end
  from (select count(*) as n from public.violations
        where user_id = p_user and created_at > now() - interval '90 days') v;
$$;

create or replace function private.is_blocked(p_user uuid)
returns boolean
language sql stable
set search_path = ''
as $$
  select private.sanction(p_user) in ('suspended', 'banned');
$$;

create or replace function private.can_sell_in(p_user uuid, p_sector public.sector)
returns boolean
language sql stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles p
    join public.sector_rules r on r.sector = p_sector
    where p.id = p_user
      and p.role = 'seller'
      and p.verifications @> r.required_verifications
  );
$$;

create or replace function private.accepted_seller(p_request uuid)
returns uuid
language sql stable
security definer
set search_path = ''
as $$
  select o.seller_id
  from public.requests r
  join public.offers o on o.id = r.accepted_offer_id
  where r.id = p_request;
$$;

-- Contact gate: buyer accepted this seller's offer AND the seller paid the
-- unlock fee or has an active subscription.
create or replace function private.contact_open(p_request uuid)
returns boolean
language sql stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.requests r
    join public.offers o on o.id = r.accepted_offer_id
    join public.profiles s on s.id = o.seller_id
    where r.id = p_request
      and (s.subscribed_until > now()
           or exists (select 1 from public.contact_unlocks u
                      where u.request_id = r.id and u.seller_id = o.seller_id))
  );
$$;

create or replace function private.has_offered(p_request uuid)
returns boolean
language sql stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.offers o
                 where o.request_id = p_request and o.seller_id = auth.uid());
$$;

create or replace function private.is_buyer_of(p_request uuid)
returns boolean
language sql stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.requests r
                 where r.id = p_request and r.buyer_id = auth.uid());
$$;

create or replace function private.can_offer_on(p_request uuid)
returns boolean
language sql stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.requests r
                 where r.id = p_request and r.status = 'open' and r.expires_at > now()
                   and r.buyer_id <> auth.uid()
                   and private.can_sell_in(auth.uid(), r.sector));
$$;

create or replace function private.is_participant(p_request uuid)
returns boolean
language sql stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.requests r where r.id = p_request and r.buyer_id = auth.uid())
      or private.accepted_seller(p_request) = auth.uid();
$$;

-- ------------------------------------------------------------- RPC API

create or replace function public.accept_offer(p_offer uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_request uuid;
begin
  select o.request_id into v_request
  from public.offers o
  join public.requests r on r.id = o.request_id
  where o.id = p_offer and r.buyer_id = auth.uid() and r.status = 'open'
  for update of r;
  if v_request is null then
    raise exception 'offer not found or request not open' using errcode = '42501';
  end if;
  update public.requests
     set status = 'matched', accepted_offer_id = p_offer, matched_at = now()
   where id = v_request;
  perform private.audit('accept_offer', p_offer);
end;
$$;

create or replace function public.complete_deal(p_request uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.requests
     set status = 'completed', completed_at = now()
   where id = p_request and buyer_id = auth.uid() and status = 'matched';
  if not found then
    raise exception 'deal not found or not matched' using errcode = '42501';
  end if;
  perform private.audit('complete_deal', p_request);
end;
$$;

-- The only way to read a phone number. Every reveal is audited.
create or replace function public.get_contact(p_request uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_buyer uuid;
  v_seller uuid := private.accepted_seller(p_request);
  v_phone text;
begin
  select buyer_id into v_buyer from public.requests where id = p_request;
  if not private.contact_open(p_request) then
    return null;
  end if;
  if auth.uid() = v_buyer then
    select phone into v_phone from auth.users where id = v_seller;
  elsif auth.uid() = v_seller then
    select phone into v_phone from auth.users where id = v_buyer;
  else
    return null;
  end if;
  perform private.audit('get_contact', p_request);
  return v_phone;
end;
$$;

create or replace function public.place_bid(p_listing uuid, p_amount int)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_round int;
  v_id uuid;
begin
  if private.is_blocked(auth.uid()) then
    raise exception 'account restricted' using errcode = '42501';
  end if;
  perform 1 from public.listings
   where id = p_listing and status = 'active' and negotiable and expires_at > now()
     and seller_id <> auth.uid()
   for update;
  if not found then
    raise exception 'listing not open for bids' using errcode = '42501';
  end if;
  if exists (select 1 from public.bids where listing_id = p_listing and buyer_id = auth.uid()
             and status in ('pending', 'accepted')) then
    raise exception 'a bid is already pending' using errcode = '42501';
  end if;
  select count(*) + 1 into v_round from public.bids
   where listing_id = p_listing and buyer_id = auth.uid();
  if v_round > 3 then
    raise exception 'no bid rounds left' using errcode = '42501';
  end if;
  insert into public.bids (listing_id, buyer_id, amount, round)
  values (p_listing, auth.uid(), p_amount, v_round)
  returning id into v_id;
  return v_id;
end;
$$;

-- Seller: 'reject' or 'counter' a pending bid.
create or replace function public.respond_bid(p_bid uuid, p_action text, p_counter int default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_action not in ('reject', 'counter') or (p_action = 'counter' and coalesce(p_counter, 0) <= 0) then
    raise exception 'invalid action' using errcode = '22023';
  end if;
  update public.bids b
     set status = case p_action when 'reject' then 'rejected'::public.bid_status
                                else 'countered'::public.bid_status end,
         counter_amount = case p_action when 'counter' then p_counter end
    from public.listings l
   where b.id = p_bid and l.id = b.listing_id and l.seller_id = auth.uid() and b.status = 'pending';
  if not found then
    raise exception 'bid not found' using errcode = '42501';
  end if;
end;
$$;

-- Seller accepts a pending bid, or buyer accepts a counter. Creates a
-- matched request + offer so chat, contact gate and reviews apply.
create or replace function public.agree_bid(p_bid uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.bids;
  l public.listings;
  v_price int;
  v_request uuid;
  v_offer uuid;
begin
  select * into b from public.bids where id = p_bid for update;
  select * into l from public.listings where id = b.listing_id for update;
  if b.id is null or l.id is null or l.status is distinct from 'active' then
    raise exception 'bid not found' using errcode = '42501';
  end if;
  if b.status = 'pending' and l.seller_id = auth.uid() then
    v_price := b.amount;
  elsif b.status = 'countered' and b.buyer_id = auth.uid() then
    v_price := b.counter_amount;
  else
    raise exception 'not allowed' using errcode = '42501';
  end if;

  update public.bids set status = 'accepted' where id = b.id;
  update public.listings set status = 'sold' where id = l.id;

  insert into public.requests (buyer_id, sector, title, specs, budget_min, budget_max, city, status, matched_at)
  values (b.buyer_id, l.sector, l.title, l.specs, v_price, v_price, l.city, 'matched', now())
  returning id into v_request;
  insert into public.offers (request_id, seller_id, price, notes)
  values (v_request, l.seller_id, v_price, 'سعر متفق عليه بالسَّوْم على العرض')
  returning id into v_offer;
  update public.requests set accepted_offer_id = v_offer where id = v_request;

  perform private.audit('agree_bid', b.id);
  return v_request;
end;
$$;

create or replace function public.reply_to_review(p_review uuid, p_reply text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.reviews
     set seller_reply = p_reply
   where id = p_review and seller_id = auth.uid() and seller_reply is null;
  if not found then
    raise exception 'review not found or already answered' using errcode = '42501';
  end if;
end;
$$;

create or replace function public.renew_listing(p_listing uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.listings
     set expires_at = now() + interval '30 days'
   where id = p_listing and seller_id = auth.uid() and status = 'active';
$$;

-- Trust score 0–100, same formula as lib/core/trust.dart.
create or replace function public.seller_trust(p_seller uuid)
returns int
language sql stable
security definer
set search_path = ''
as $$
  with rv as (
    select sum(power(0.5, extract(epoch from now() - created_at) / 86400 / 180)
               * (quality + accuracy + punctuality + conduct) / 20.0)
           / nullif(sum(power(0.5, extract(epoch from now() - created_at) / 86400 / 180)), 0) as rating
    from public.reviews where seller_id = p_seller and not hidden
  ), deals as (
    select count(*) filter (where r.status in ('matched', 'completed')) as accepted,
           count(*) filter (where r.status = 'completed') as completed
    from public.requests r join public.offers o on o.id = r.accepted_offer_id
    where o.seller_id = p_seller
  ), speed as (
    select avg(extract(epoch from o.created_at - r.created_at) / 3600) as hours
    from public.offers o join public.requests r on r.id = o.request_id
    where o.seller_id = p_seller
  )
  select least(100, greatest(0, round(
      60 * coalesce(rv.rating, 0.6)
    + 15 * case when deals.accepted = 0 then 0.5 else deals.completed::numeric / deals.accepted end
    + 10 * (1 - least(1, greatest(0, (coalesce(speed.hours, 24) - 1) / 23)))
    + 15 * cardinality(p.verifications)::numeric / 4
  )))::int
  from public.profiles p, rv, deals, speed
  where p.id = p_seller;
$$;

-- Called only by the payment webhook (Edge Function, service role) after
-- verifying the gateway signature. Idempotent on gateway_ref.
create or replace function private.confirm_unlock(
  p_request uuid, p_seller uuid, p_gateway text, p_gateway_ref text,
  p_idempotency_key text, p_amount_halalas int)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_payment uuid;
  v_fee int;
begin
  if private.accepted_seller(p_request) is distinct from p_seller then
    raise exception 'seller was not chosen for this request';
  end if;
  select r.unlock_fee_halalas into v_fee
  from public.requests q join public.sector_rules r on r.sector = q.sector
  where q.id = p_request;
  if p_amount_halalas < v_fee then
    raise exception 'amount below unlock fee';
  end if;
  insert into public.payments (user_id, kind, amount_halalas, gateway, gateway_ref, idempotency_key, status)
  values (p_seller, 'unlock', p_amount_halalas, p_gateway, p_gateway_ref, p_idempotency_key, 'paid')
  on conflict (gateway_ref) do nothing
  returning id into v_payment;
  if v_payment is null then
    return; -- webhook retry: already recorded
  end if;
  insert into public.contact_unlocks (request_id, seller_id, payment_id)
  values (p_request, p_seller, v_payment)
  on conflict do nothing;
  insert into private.audit_log (actor, action, target) values (p_seller, 'unlock_paid', p_request);
end;
$$;

-- --------------------------------------------------------------- RLS

alter table public.profiles enable row level security;
alter table public.sector_rules enable row level security;
alter table public.requests enable row level security;
alter table public.offers enable row level security;
alter table public.listings enable row level security;
alter table public.bids enable row level security;
alter table public.messages enable row level security;
alter table public.reviews enable row level security;
alter table public.payments enable row level security;
alter table public.contact_unlocks enable row level security;
alter table public.violations enable row level security;

-- Nothing for anonymous users.
revoke all on all tables in schema public from anon;
revoke all on all functions in schema public from anon, public;

-- profiles: public card info; users edit only name and city.
create policy profiles_read on public.profiles for select to authenticated using (true);
create policy profiles_insert_self on public.profiles for insert to authenticated
  with check (id = auth.uid() and role in ('buyer', 'seller') and verifications = '{}'
              and subscribed_until is null);
create policy profiles_update_self on public.profiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());
revoke update on public.profiles from authenticated;
grant update (display_name, city) on public.profiles to authenticated;

create policy sector_rules_read on public.sector_rules for select to authenticated using (true);

-- requests: buyers see their own; sellers see open ones and ones they offered on.
-- (requests and offers policies reference each other only through
-- SECURITY DEFINER helpers, which avoids RLS infinite recursion.)
create policy requests_read on public.requests for select to authenticated using (
  buyer_id = auth.uid()
  or (status = 'open' and expires_at > now()
      and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'seller'))
  or private.has_offered(requests.id)
);
create policy requests_insert on public.requests for insert to authenticated with check (
  buyer_id = auth.uid() and status = 'open' and accepted_offer_id is null
  and not private.is_blocked(auth.uid())
);
-- No update/delete policy: transitions go through accept_offer/complete_deal.

-- offers: the seller and the request's buyer.
create policy offers_read on public.offers for select to authenticated using (
  seller_id = auth.uid() or private.is_buyer_of(request_id)
);
create policy offers_insert on public.offers for insert to authenticated with check (
  seller_id = auth.uid()
  and not private.is_blocked(auth.uid())
  and private.can_offer_on(request_id)
);

-- listings: active ones are public to signed-in users; sellers manage their own.
create policy listings_read on public.listings for select to authenticated using (
  seller_id = auth.uid() or (status = 'active' and expires_at > now())
);
create policy listings_insert on public.listings for insert to authenticated with check (
  seller_id = auth.uid()
  and status = 'active'
  and not private.is_blocked(auth.uid())
  and private.can_sell_in(auth.uid(), sector)
  and exists (select 1 from public.sector_rules r where r.sector = listings.sector and r.listings_enabled)
);
create policy listings_update_own on public.listings for update to authenticated
  using (seller_id = auth.uid()) with check (seller_id = auth.uid());
revoke update on public.listings from authenticated;
grant update (title, specs, price, negotiable, city) on public.listings to authenticated;

-- bids: the bidder and the listing's seller. Writes via place_bid/respond_bid/agree_bid.
create policy bids_read on public.bids for select to authenticated using (
  buyer_id = auth.uid()
  or exists (select 1 from public.listings l where l.id = listing_id and l.seller_id = auth.uid())
);

-- messages: only the two deal participants, and not while suspended.
create policy messages_read on public.messages for select to authenticated
  using (private.is_participant(request_id));
create policy messages_insert on public.messages for insert to authenticated with check (
  sender_id = auth.uid()
  and private.accepted_seller(request_id) is not null
  and private.is_participant(request_id)
  and not private.is_blocked(auth.uid())
);

-- reviews: visible unless hidden by moderation; only the buyer of a
-- completed deal, once, about the chosen seller.
create policy reviews_read on public.reviews for select to authenticated
  using (not hidden or reviewer_id = auth.uid() or seller_id = auth.uid());
create policy reviews_insert on public.reviews for insert to authenticated with check (
  reviewer_id = auth.uid()
  and seller_reply is null
  and hidden = false
  and exists (select 1 from public.requests r
              where r.id = request_id and r.buyer_id = auth.uid() and r.status = 'completed')
  and seller_id = private.accepted_seller(request_id)
);

-- payments, unlocks, violations: read your own; written only server-side.
create policy payments_read_own on public.payments for select to authenticated
  using (user_id = auth.uid());
create policy unlocks_read on public.contact_unlocks for select to authenticated
  using (seller_id = auth.uid()
         or exists (select 1 from public.requests r where r.id = request_id and r.buyer_id = auth.uid()));
create policy violations_read_own on public.violations for select to authenticated
  using (user_id = auth.uid());

-- Function access: RPCs for signed-in users only; private.* for nobody but
-- the service role and the definer functions that call them.
grant execute on function
  public.accept_offer(uuid), public.complete_deal(uuid), public.get_contact(uuid),
  public.place_bid(uuid, int), public.respond_bid(uuid, text, int), public.agree_bid(uuid),
  public.reply_to_review(uuid, text), public.renew_listing(uuid), public.seller_trust(uuid)
  to authenticated;
revoke all on all functions in schema private from public, anon, authenticated;
grant usage on schema private to service_role;
grant execute on function private.confirm_unlock(uuid, uuid, text, text, text, int) to service_role;

-- RLS policies call these helpers as the querying user, so they must stay
-- executable through policy evaluation: grant usage on the schema and
-- execute on the read-only helpers only.
grant usage on schema private to authenticated;
grant execute on function
  private.is_blocked(uuid), private.can_sell_in(uuid, public.sector),
  private.accepted_seller(uuid), private.is_participant(uuid), private.sanction(uuid),
  private.has_offered(uuid), private.is_buyer_of(uuid), private.can_offer_on(uuid),
  private.mask_contacts(text), private.token_digits(text)
  to authenticated;

-- -------------------------------------------------------------- checks
-- Run after `supabase db reset` (as the postgres user), then delete nothing:
--   select * from private.mask_contacts('كلمني 0551234567');          -- masked, {phone}
--   select * from private.mask_contacts('صفر خمسة خمسة 1234567 تمام'); -- masked, {phone}
--   select * from private.mask_contacts('موديل 2019 ممشى 120000 كم');  -- unchanged, {}
--   select * from private.mask_contacts('ضيفني سناب: ali_najran');     -- handle masked
