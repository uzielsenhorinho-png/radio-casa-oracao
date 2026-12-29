-- =====================================================================
-- Regiões, pastor de região, cargos (funções da igreja) e meu_acesso().
-- Segue a regra das migrações anteriores: tudo negado por padrão.
-- =====================================================================

-- ---------- Tabelas ----------
create table public.regioes (
  id             uuid primary key default gen_random_uuid(),
  nome           text not null unique check (length(btrim(nome)) > 0),
  ativa          boolean not null default true,
  criado_em      timestamptz not null default now(),
  atualizado_em  timestamptz not null default now()
);
comment on table public.regioes is 'Regiões que agrupam congregações. Só o presbítero altera.';

alter table public.congregacoes
  add column regiao_id uuid references public.regioes (id) on delete set null;
create index on public.congregacoes (regiao_id);

create table public.vinculos_regiao (
  id             uuid primary key default gen_random_uuid(),
  perfil_id      uuid not null references public.perfis (id) on delete cascade,
  regiao_id      uuid not null references public.regioes (id) on delete cascade,
  criado_em      timestamptz not null default now(),
  atualizado_em  timestamptz not null default now(),
  unique (perfil_id, regiao_id)
);
comment on table public.vinculos_regiao is 'Pastores de região. Só o presbítero cria ou remove, e nunca o próprio.';
create index on public.vinculos_regiao (regiao_id);

create table public.cargos (
  id             uuid primary key default gen_random_uuid(),
  nome           text not null unique check (length(btrim(nome)) > 0),
  descricao      text,
  ativo          boolean not null default true,
  criado_em      timestamptz not null default now(),
  atualizado_em  timestamptz not null default now()
);
comment on table public.cargos is 'Funções da igreja (lista editável). Não dá permissão nenhuma: permissões vêm do tipo "papel".';

create table public.pessoa_cargos (
  id              uuid primary key default gen_random_uuid(),
  perfil_id       uuid not null references public.perfis (id) on delete cascade,
  congregacao_id  uuid not null references public.congregacoes (id) on delete cascade,
  cargo_id        uuid not null references public.cargos (id) on delete restrict,
  criado_em       timestamptz not null default now(),
  atualizado_em   timestamptz not null default now(),
  unique (perfil_id, congregacao_id, cargo_id)
);
comment on table public.pessoa_cargos is 'Quem exerce qual cargo em qual congregação.';
create index on public.pessoa_cargos (congregacao_id);
create index on public.pessoa_cargos (cargo_id);

-- ---------- Funções de permissão ----------
-- Agora o pastor da região (perfil e região ativos) também administra.
create or replace function privado.administra(cong uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select privado.e_presbitero()
      or privado.tem_papel(cong, array['pastor', 'secretario']::public.papel[])
      or exists (
        select 1
        from public.congregacoes c
        join public.regioes r on r.id = c.regiao_id and r.ativa
        join public.vinculos_regiao vr on vr.regiao_id = r.id
        join public.perfis p on p.id = vr.perfil_id and p.ativo
        where c.id = cong and vr.perfil_id = auth.uid());
$$;

-- A pessoa tem vínculo nesta congregação? Só responde a quem a administra.
create function privado.pode_receber_cargo(cong uuid, alvo uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select privado.e_presbitero() or (privado.administra(cong) and exists (
    select 1 from public.vinculos v where v.congregacao_id = cong and v.perfil_id = alvo));
$$;
revoke execute on function privado.pode_receber_cargo(uuid, uuid) from public, anon;
grant execute on function privado.pode_receber_cargo(uuid, uuid) to authenticated;

-- A região de uma congregação define quem a administra: só o presbítero muda.
create or replace function public.proteger_congregacao() returns trigger
language plpgsql set search_path = '' as $$
begin
  if current_user = 'authenticated' and not privado.e_presbitero()
     and (new.id, new.sede, new.ativa, new.regiao_id)
         is distinct from (old.id, old.sede, old.ativa, old.regiao_id) then
    raise exception 'Só o presbítero altera sede/ativa/região de uma congregação' using errcode = '42501';
  end if;
  return new;
end $$;

-- ---------- Gatilhos e RLS ----------
do $$
declare t text;
begin
  foreach t in array array['regioes', 'vinculos_regiao', 'cargos', 'pessoa_cargos']
  loop
    execute format('create trigger carimbar before insert or update on public.%I
                    for each row execute function public.carimbar_datas()', t);
    execute format('create trigger auditar after insert or update or delete on public.%I
                    for each row execute function public.registrar_auditoria()', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('alter table public.%I force row level security', t);
    execute format('revoke all on public.%I from public, anon, authenticated', t);
  end loop;
end $$;

-- ---------- Privilégios ----------
grant select (id, nome) on public.regioes to anon;
grant select, insert, update, delete on public.regioes, public.cargos to authenticated;
grant select, insert, delete on public.vinculos_regiao, public.pessoa_cargos to authenticated;

-- ---------- Políticas ----------
create policy publico_ve on public.regioes for select to anon
  using (ativa);
create policy ver on public.regioes for select to authenticated
  using (true);
create policy editar on public.regioes for all to authenticated
  using (privado.e_presbitero()) with check (privado.e_presbitero());

create policy ver on public.vinculos_regiao for select to authenticated
  using (perfil_id = auth.uid() or privado.e_presbitero());
create policy criar on public.vinculos_regiao for insert to authenticated
  with check (privado.e_presbitero() and perfil_id <> auth.uid());
create policy apagar on public.vinculos_regiao for delete to authenticated
  using (privado.e_presbitero() and perfil_id <> auth.uid());

create policy ver on public.cargos for select to authenticated
  using (true);
create policy editar on public.cargos for all to authenticated
  using (privado.e_presbitero()) with check (privado.e_presbitero());

create policy ver on public.pessoa_cargos for select to authenticated
  using (perfil_id = auth.uid() or privado.administra(congregacao_id));
create policy criar on public.pessoa_cargos for insert to authenticated
  with check (privado.administra(congregacao_id)
              and privado.pode_receber_cargo(congregacao_id, perfil_id)
              and exists (select 1 from public.cargos c where c.id = cargo_id and c.ativo));
create policy apagar on public.pessoa_cargos for delete to authenticated
  using (privado.administra(congregacao_id));

-- Sem isto o pastor de região não enxergaria (nem conseguiria alterar) congregação
-- não publicada ou agenda interna de congregação onde não tem vínculo.
alter policy ver on public.congregacoes
  using ((publicada and ativa) or privado.e_presbitero() or privado.e_membro(id)
         or privado.administra(id));
alter policy ver on public.cultos
  using (publico or privado.e_presbitero() or privado.e_membro(congregacao_id)
         or privado.administra(congregacao_id));

-- ---------- meu_acesso(): o que o próprio usuário pode (para montar o menu) ----------
-- Exposta de propósito pela API. Não recebe parâmetros: só lê auth.uid().
create function public.meu_acesso() returns jsonb
language sql stable security definer set search_path = '' as $$
  with eu as (
    select p.id, p.nome, p.ativo from (select auth.uid() as uid) s
    left join public.perfis p on p.id = s.uid
  )
  select jsonb_build_object(
    'nome', eu.nome,
    'ativo', coalesce(eu.ativo, false),
    'e_presbitero', privado.e_presbitero(),
    'congregacoes', coalesce((
      select jsonb_agg(jsonb_build_object(
               'congregacao_id', c.id, 'congregacao_nome', c.nome, 'papel', v.papel)
             order by c.nome, v.papel)
      from public.vinculos v join public.congregacoes c on c.id = v.congregacao_id
      where v.perfil_id = eu.id and eu.ativo), '[]'::jsonb),
    'regioes', coalesce((
      select jsonb_agg(jsonb_build_object('regiao_id', r.id, 'regiao_nome', r.nome) order by r.nome)
      from public.vinculos_regiao vr join public.regioes r on r.id = vr.regiao_id and r.ativa
      where vr.perfil_id = eu.id and eu.ativo), '[]'::jsonb),
    'cargos', coalesce((
      select jsonb_agg(jsonb_build_object(
               'cargo_id', k.id, 'cargo_nome', k.nome,
               'congregacao_id', c.id, 'congregacao_nome', c.nome)
             order by c.nome, k.nome)
      from public.pessoa_cargos pc
      join public.cargos k on k.id = pc.cargo_id and k.ativo
      join public.congregacoes c on c.id = pc.congregacao_id
      where pc.perfil_id = eu.id and eu.ativo), '[]'::jsonb))
  from eu;
$$;
revoke execute on function public.meu_acesso() from public, anon;
grant execute on function public.meu_acesso() to authenticated;

-- ---------- Semente ----------
insert into public.cargos (nome) values
  ('Portaria'), ('Ministro de louvor'), ('Conselheira'), ('Tesouraria');
