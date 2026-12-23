-- =====================================================================
-- Pasly Astreinte : surveillance du téléphone d'astreinte
-- Le téléphone réglé comme « téléphone d'astreinte » note son dernier échange avec le serveur.
-- Les téléphones personnels ne sont pas suivis. Aucune position ni identité de personne.
-- À exécuter une fois dans Supabase > SQL Editor (projet mairie-pasly). Ne supprime aucune donnée.
-- =====================================================================
create table if not exists public.astreinte_presence (
  appareil uuid primary key,
  systeme text,
  vu_le timestamptz not null default now(),
  en_attente int not null default 0 check (en_attente >= 0)
);
alter table public.astreinte_presence enable row level security;
revoke all on public.astreinte_presence from anon, authenticated;
grant select, delete on public.astreinte_presence to authenticated;
drop policy if exists "presence lecture" on public.astreinte_presence;
create policy "presence lecture" on public.astreinte_presence for select to authenticated
  using (public.mon_role() = any (array['admin','contributeur']));
drop policy if exists "presence suppression" on public.astreinte_presence;
create policy "presence suppression" on public.astreinte_presence for delete to authenticated
  using (public.mon_role() = 'admin');

-- L'heure est celle du serveur : un téléphone mal réglé ne fausse pas la surveillance
create or replace function public.astreinte_noter_presence(p_appareil uuid, p_systeme text, p_en_attente int) returns void
language plpgsql security definer set search_path to 'public' as $$
begin
  if coalesce(public.mon_role(), '') <> all (array['admin','contributeur']) then
    raise exception 'Action non autorisée' using errcode = '42501';
  end if;
  insert into public.astreinte_presence as a (appareil, systeme, vu_le, en_attente)
  values (p_appareil, left(p_systeme, 30), clock_timestamp(), greatest(coalesce(p_en_attente, 0), 0))
  on conflict (appareil) do update set systeme = excluded.systeme, vu_le = excluded.vu_le, en_attente = excluded.en_attente;
end; $$;
revoke execute on function public.astreinte_noter_presence(uuid, text, int) from public, anon;
grant execute on function public.astreinte_noter_presence(uuid, text, int) to authenticated;
