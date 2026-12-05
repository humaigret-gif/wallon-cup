-- 05 : RAPPELS DE PRONOS (notifications) : tables + fonction qui repère qui doit être prévenu
-- À exécuter une seule fois dans Supabase > SQL Editor. Sûr à relancer.

-- 1. Appareils des joueurs qui ont activé les rappels
create table if not exists public.push_subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  endpoint text not null unique,
  p256dh text not null,
  auth_key text not null,
  created_at timestamptz not null default now()
);
alter table public.push_subscriptions enable row level security;
drop policy if exists "user reads own subscriptions" on public.push_subscriptions;
drop policy if exists "user inserts own subscriptions" on public.push_subscriptions;
drop policy if exists "user updates own subscriptions" on public.push_subscriptions;
drop policy if exists "user deletes own subscriptions" on public.push_subscriptions;
create policy "user reads own subscriptions" on public.push_subscriptions for select to authenticated using (auth.uid() = user_id);
create policy "user inserts own subscriptions" on public.push_subscriptions for insert to authenticated with check (auth.uid() = user_id);
create policy "user updates own subscriptions" on public.push_subscriptions for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "user deletes own subscriptions" on public.push_subscriptions for delete to authenticated using (auth.uid() = user_id);
revoke all on public.push_subscriptions from anon;

-- 2. Journal : un rappel au maximum par joueur et par match
create table if not exists public.push_log (
  user_id uuid not null references public.profiles(id) on delete cascade,
  match_id uuid not null references public.matches(id) on delete cascade,
  sent_at timestamptz not null default now(),
  primary key (user_id, match_id)
);
alter table public.push_log enable row level security;   -- aucune règle : invisible depuis le site
revoke all on public.push_log from anon, authenticated;

-- 3. Qui faut-il prévenir ? Matchs qui commencent dans moins d'1 h, joueur abonné, sans prono, pas encore prévenu
create or replace function public.pending_reminders()
returns table(user_id uuid, endpoint text, p256dh text, auth_key text, match_id uuid,
              home_team text, away_team text, match_time text)
language sql security definer set search_path = public as $$
  select s.user_id, s.endpoint, s.p256dh, s.auth_key, m.id, m.home_team, m.away_team, m.match_time
  from public.matches m
  join public.push_subscriptions s on true
  where m.home_score is null
    and now() <  ((m.match_date + m.match_time::time) at time zone 'Europe/Paris')
    and now() >= ((m.match_date + m.match_time::time) at time zone 'Europe/Paris') - interval '60 minutes'
    and not exists (select 1 from public.predictions p where p.match_id = m.id and p.user_id = s.user_id)
    and not exists (select 1 from public.push_log l where l.match_id = m.id and l.user_id = s.user_id);
$$;
revoke all on function public.pending_reminders() from public, anon, authenticated;
grant execute on function public.pending_reminders() to service_role;

-- 4. Vérification : doit afficher 0 ligne (personne n'est encore abonné)
select count(*) as appareils_abonnes from public.push_subscriptions;
