-- =====================================================================
-- Auradonzap: tabelas e permissões no Supabase
-- Cole tudo isto no SQL Editor do Supabase e clique em Run (uma vez só).
-- Pode rodar de novo sem medo: o script não apaga nada.
-- =====================================================================

-- 1) Onde ficam personagens, conversas, mensagens, figurinhas e papéis de parede
create table if not exists public.aura_docs (
  collection text not null,
  id         text not null,
  data       jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  primary key (collection, id)
);
create index if not exists aura_docs_collection_idx on public.aura_docs (collection);

-- 2) Quem é "mestre do jogo" (pode editar qualquer personagem e apagar qualquer mensagem)
create table if not exists public.aura_owners (
  user_id uuid primary key references auth.users(id) on delete cascade
);

alter table public.aura_docs   enable row level security;
alter table public.aura_owners enable row level security;

create or replace function public.aura_is_owner()
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (select 1 from public.aura_owners where user_id = auth.uid());
$$;

-- 3) Permissões
drop policy if exists "aura_owners: ver a propria linha" on public.aura_owners;
create policy "aura_owners: ver a propria linha" on public.aura_owners
  for select to authenticated using (user_id = auth.uid());

-- Quem está logada lê tudo (é um jogo entre amigas)
drop policy if exists "aura_docs: ler" on public.aura_docs;
create policy "aura_docs: ler" on public.aura_docs
  for select to authenticated using (true);

-- Personagens só podem ser criados, editados e apagados pela dona (ou pelo mestre).
-- O resto (conversas, mensagens, figurinhas) qualquer pessoa logada pode mexer.
drop policy if exists "aura_docs: criar" on public.aura_docs;
create policy "aura_docs: criar" on public.aura_docs
  for insert to authenticated
  with check (collection <> 'accounts' or data->>'ownerId' = auth.uid()::text or public.aura_is_owner());

drop policy if exists "aura_docs: editar" on public.aura_docs;
create policy "aura_docs: editar" on public.aura_docs
  for update to authenticated
  using      (collection <> 'accounts' or data->>'ownerId' = auth.uid()::text or public.aura_is_owner())
  with check (collection <> 'accounts' or data->>'ownerId' = auth.uid()::text or public.aura_is_owner());

drop policy if exists "aura_docs: apagar" on public.aura_docs;
create policy "aura_docs: apagar" on public.aura_docs
  for delete to authenticated
  using (collection <> 'accounts' or data->>'ownerId' = auth.uid()::text or public.aura_is_owner());

-- 4) Função usada pelo site para atualizar só alguns campos de um documento
create or replace function public.aura_merge(p_collection text, p_id text, p_patch jsonb)
returns void
language sql security invoker
as $$
  update public.aura_docs
     set data = data || p_patch
   where collection = p_collection and id = p_id;
$$;
grant execute on function public.aura_merge(text, text, jsonb) to authenticated;

-- 5) Mensagens em tempo real
do $$
begin
  alter publication supabase_realtime add table public.aura_docs;
exception when duplicate_object then null;
end $$;
