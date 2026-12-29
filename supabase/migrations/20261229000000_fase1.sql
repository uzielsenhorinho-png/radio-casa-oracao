-- =====================================================================
-- Fase 1: congregações, pessoas e papéis, avisos, cultos, escalas,
-- programação da rádio, configuração do site e auditoria.
-- Regra geral: tudo negado por padrão; o banco decide quem pode o quê.
-- =====================================================================

-- ---------- Privilégios padrão ----------
-- O Supabase concede tudo a anon/authenticated em objetos novos. Retiramos,
-- para que cada permissão abaixo (e nas próximas migrações) seja explícita.
alter default privileges in schema public revoke all on tables from public, anon, authenticated;
alter default privileges in schema public revoke all on sequences from public, anon, authenticated;
alter default privileges in schema public revoke all on functions from public, anon, authenticated;
revoke create on schema public from public, anon, authenticated;

-- ---------- Tipos ----------
create type public.papel as enum
  ('presbitero', 'pastor', 'secretario', 'tesoureiro', 'lider', 'midia', 'obreiro', 'membro');
comment on type public.papel is 'Função de uma pessoa dentro de uma congregação.';

-- ---------- Tabelas ----------
create table public.congregacoes (
  id            uuid primary key default gen_random_uuid(),
  nome          text not null check (length(btrim(nome)) > 0),
  cidade        text not null,
  endereco      text,
  sede          boolean not null default false,
  ativa         boolean not null default true,
  publicada     boolean not null default false,
  criado_em     timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);
comment on table public.congregacoes is 'Congregações (igrejas). Só as publicadas e ativas aparecem no site público.';

create table public.perfis (
  id            uuid primary key references auth.users (id) on delete cascade,
  nome          text not null check (length(btrim(nome)) > 0),
  telefone      text,
  ativo         boolean not null default true,
  criado_em     timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);
comment on table public.perfis is 'Dados da pessoa que tem login. Perfil inativo perde todos os poderes.';

create table public.vinculos (
  id              uuid primary key default gen_random_uuid(),
  perfil_id       uuid not null references public.perfis (id) on delete cascade,
  congregacao_id  uuid not null references public.congregacoes (id) on delete cascade,
  papel           public.papel not null,
  criado_em       timestamptz not null default now(),
  atualizado_em   timestamptz not null default now(),
  unique (perfil_id, congregacao_id, papel)
);
comment on table public.vinculos is 'Quem exerce qual função em qual congregação. Só o presbítero altera, e nunca o próprio.';
create index on public.vinculos (congregacao_id);

create table public.avisos (
  id              uuid primary key default gen_random_uuid(),
  congregacao_id  uuid references public.congregacoes (id) on delete cascade,
  titulo          text not null,
  texto           text not null,
  destinatarios   public.papel[] not null default '{}',
  publico         boolean not null default false,
  criado_em       timestamptz not null default now(),
  atualizado_em   timestamptz not null default now()
);
comment on table public.avisos is 'Avisos. congregacao_id vazio = todas; destinatarios vazio = todos os papéis; publico = visível no site.';
create index on public.avisos (congregacao_id);

create table public.cultos (
  id              uuid primary key default gen_random_uuid(),
  congregacao_id  uuid references public.congregacoes (id) on delete cascade,
  titulo          text not null,
  descricao       text,
  dia_semana      smallint check (dia_semana between 0 and 6),
  data            date,
  hora            time not null,
  publico         boolean not null default false,
  criado_em       timestamptz not null default now(),
  atualizado_em   timestamptz not null default now(),
  check (num_nonnulls(dia_semana, data) = 1)
);
comment on table public.cultos is 'Agenda: culto semanal (dia_semana, 0 = domingo) ou evento com data. congregacao_id vazio = todas.';
create index on public.cultos (congregacao_id);

create table public.escalas (
  id              uuid primary key default gen_random_uuid(),
  congregacao_id  uuid not null references public.congregacoes (id) on delete cascade,
  titulo          text not null,
  data            date not null,
  hora            time,
  local           text,
  observacao      text,
  criado_em       timestamptz not null default now(),
  atualizado_em   timestamptz not null default now()
);
comment on table public.escalas is 'Escalas de serviço de uma congregação.';
create index on public.escalas (congregacao_id);

create table public.escala_participantes (
  id             uuid primary key default gen_random_uuid(),
  escala_id      uuid not null references public.escalas (id) on delete cascade,
  perfil_id      uuid not null references public.perfis (id) on delete cascade,
  funcao         text,
  confirmacao    text not null default 'pendente'
                 check (confirmacao in ('pendente', 'confirmado', 'recusado')),
  respondido_em  timestamptz,
  criado_em      timestamptz not null default now(),
  atualizado_em  timestamptz not null default now(),
  unique (escala_id, perfil_id)
);
comment on table public.escala_participantes is 'Quem está em cada escala e se confirmou. Cada obreiro vê e responde só a própria linha.';
create index on public.escala_participantes (perfil_id);

create table public.radio_programas (
  id             uuid primary key default gen_random_uuid(),
  titulo         text not null,
  apresentador   text,
  descricao      text,
  dia_semana     smallint not null check (dia_semana between 0 and 6),
  hora_inicio    time not null,
  hora_fim       time,
  ativo          boolean not null default true,
  criado_em      timestamptz not null default now(),
  atualizado_em  timestamptz not null default now()
);
comment on table public.radio_programas is 'Grade da rádio. Programas ativos são públicos; só mídia e presbítero editam.';

create table public.config_site (
  chave          text primary key,
  valor          jsonb not null,
  criado_em      timestamptz not null default now(),
  atualizado_em  timestamptz not null default now()
);
comment on table public.config_site is 'Configuração PÚBLICA do site (cores, redes sociais etc.). Nunca guardar segredos aqui.';

create table public.auditoria (
  id           bigint generated always as identity primary key,
  usuario_id   uuid,
  tabela       text not null,
  acao         text not null,
  registro_id  text,
  antes        jsonb,
  depois       jsonb,
  quando       timestamptz not null default now()
);
comment on table public.auditoria is 'Histórico de toda alteração. Só acrescenta: ninguém edita nem apaga. usuario_id vazio = feito pelo servidor/painel.';
create index on public.auditoria (tabela, quando desc);

-- ---------- Funções de permissão ----------
-- security definer: consultam vinculos/escalas sem passar pelo RLS (evita
-- recursão). O dono das funções precisa ter BYPASSRLS (no Supabase, "postgres" tem).
create function public.e_presbitero() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.vinculos v join public.perfis p on p.id = v.perfil_id
    where v.perfil_id = auth.uid() and p.ativo and v.papel = 'presbitero');
$$;

create function public.tem_papel(cong uuid, papeis public.papel[]) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.vinculos v join public.perfis p on p.id = v.perfil_id
    where v.perfil_id = auth.uid() and p.ativo
      and v.congregacao_id = cong and v.papel = any (papeis));
$$;

-- Tem um dos papéis em alguma congregação? papeis vazio = qualquer vínculo.
create function public.tem_papel_em_alguma(papeis public.papel[]) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.vinculos v join public.perfis p on p.id = v.perfil_id
    where v.perfil_id = auth.uid() and p.ativo
      and (cardinality(papeis) = 0 or v.papel = any (papeis)));
$$;

-- Vínculo qualquer do usuário na congregação (cong vazio = em qualquer uma).
create function public.e_membro(cong uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.vinculos v join public.perfis p on p.id = v.perfil_id
    where v.perfil_id = auth.uid() and p.ativo
      and (cong is null or v.congregacao_id = cong));
$$;

-- Presbítero, pastor ou secretário: quem administra a congregação.
create function public.administra(cong uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select public.e_presbitero()
      or public.tem_papel(cong, array['pastor', 'secretario']::public.papel[]);
$$;

-- Posso ver o perfil desta pessoa porque administro uma congregação dela?
create function public.administra_perfil(alvo uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.vinculos v
    where v.perfil_id = alvo and public.administra(v.congregacao_id));
$$;

create function public.administra_escala(escala uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.escalas e
    where e.id = escala and public.administra(e.congregacao_id));
$$;

create function public.participa_escala(escala uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select public.e_membro(null) and exists (
    select 1 from public.escala_participantes ep
    where ep.escala_id = escala and ep.perfil_id = auth.uid());
$$;

-- A pessoa pode ser escalada aqui? Só responde a quem administra a escala.
create function public.pode_escalar(escala uuid, alvo uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select public.e_presbitero() or exists (
    select 1 from public.escalas e join public.vinculos v on v.congregacao_id = e.congregacao_id
    where e.id = escala and v.perfil_id = alvo and public.administra(e.congregacao_id));
$$;

-- ---------- Proteções por coluna ----------
-- Valem para usuários do app; o servidor/painel SQL (manutenção) não é afetado.
create function public.carimbar_datas() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'INSERT' then new.criado_em := now();
  else new.criado_em := old.criado_em;
  end if;
  new.atualizado_em := now();
  return new;
end $$;

create function public.proteger_congregacao() returns trigger
language plpgsql set search_path = '' as $$
begin
  if current_user = 'authenticated' and not public.e_presbitero()
     and (new.id, new.sede, new.ativa) is distinct from (old.id, old.sede, old.ativa) then
    raise exception 'Só o presbítero altera sede/ativa de uma congregação' using errcode = '42501';
  end if;
  return new;
end $$;

create function public.proteger_perfil() returns trigger
language plpgsql set search_path = '' as $$
begin
  if current_user = 'authenticated'
     and new.ativo is distinct from old.ativo
     and (not public.e_presbitero() or old.id = auth.uid()) then
    raise exception 'Só o presbítero ativa/desativa outra pessoa' using errcode = '42501';
  end if;
  return new;
end $$;

create function public.proteger_participante() returns trigger
language plpgsql set search_path = '' as $$
begin
  if current_user = 'authenticated' and not public.administra_escala(old.escala_id)
     and new.funcao is distinct from old.funcao then
    raise exception 'Você só pode alterar a própria confirmação' using errcode = '42501';
  end if;
  if new.confirmacao is distinct from old.confirmacao then
    new.respondido_em := now();
  else
    new.respondido_em := old.respondido_em;
  end if;
  return new;
end $$;

create trigger proteger before update on public.congregacoes
  for each row execute function public.proteger_congregacao();
create trigger proteger before update on public.perfis
  for each row execute function public.proteger_perfil();
create trigger proteger before update on public.escala_participantes
  for each row execute function public.proteger_participante();

-- ---------- Auditoria ----------
create function public.registrar_auditoria() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_antes  jsonb := case when tg_op <> 'INSERT' then to_jsonb(old) end;
  v_depois jsonb := case when tg_op <> 'DELETE' then to_jsonb(new) end;
begin
  insert into public.auditoria (usuario_id, tabela, acao, registro_id, antes, depois)
  values (auth.uid(), tg_table_name, tg_op,
          coalesce(v_depois ->> 'id', v_antes ->> 'id', v_depois ->> 'chave', v_antes ->> 'chave'),
          v_antes, v_depois);
  return null;
end $$;

create function public.bloquear_alteracao_auditoria() returns trigger
language plpgsql set search_path = '' as $$
begin
  raise exception 'A auditoria não pode ser alterada nem apagada' using errcode = '42501';
end $$;

create trigger imutavel before update or delete or truncate on public.auditoria
  for each statement execute function public.bloquear_alteracao_auditoria();

do $$
declare t text;
begin
  foreach t in array array['congregacoes', 'perfis', 'vinculos', 'avisos', 'cultos',
                           'escalas', 'escala_participantes', 'radio_programas', 'config_site']
  loop
    execute format('create trigger carimbar before insert or update on public.%I
                    for each row execute function public.carimbar_datas()', t);
    execute format('create trigger auditar after insert or update or delete on public.%I
                    for each row execute function public.registrar_auditoria()', t);
  end loop;
  foreach t in array array['congregacoes', 'perfis', 'vinculos', 'avisos', 'cultos',
                           'escalas', 'escala_participantes', 'radio_programas', 'config_site',
                           'auditoria']
  loop
    execute format('alter table public.%I enable row level security', t);
    execute format('alter table public.%I force row level security', t);
    execute format('revoke all on public.%I from public, anon, authenticated', t);
  end loop;
end $$;

-- ---------- Privilégios (primeira barreira; o RLS é a segunda) ----------
revoke all on all sequences in schema public from public, anon, authenticated;
revoke all on all functions in schema public from public, anon, authenticated;
revoke insert, update, delete, truncate on public.auditoria from service_role;

grant usage on schema public to anon, authenticated;

grant select on public.congregacoes, public.avisos, public.cultos,
                public.radio_programas, public.config_site to anon;

grant select, insert, delete on public.congregacoes, public.vinculos, public.avisos, public.cultos,
  public.escalas, public.escala_participantes, public.radio_programas, public.config_site
  to authenticated;
grant update on public.congregacoes, public.vinculos, public.avisos, public.cultos,
  public.escalas, public.radio_programas, public.config_site to authenticated;
-- Em participantes, pessoa e escala são imutáveis (para trocar: apagar e incluir).
grant update (funcao, confirmacao) on public.escala_participantes to authenticated;
grant select, insert on public.perfis to authenticated;
grant update (nome, telefone, ativo) on public.perfis to authenticated;
grant select on public.auditoria to authenticated;

grant execute on function
  public.e_presbitero(), public.tem_papel(uuid, public.papel[]),
  public.tem_papel_em_alguma(public.papel[]), public.e_membro(uuid), public.administra(uuid),
  public.administra_perfil(uuid), public.administra_escala(uuid),
  public.participa_escala(uuid), public.pode_escalar(uuid, uuid)
  to authenticated;

-- ---------- Políticas (RLS) ----------
-- anon: somente o que é público. Nenhuma política anon chama função.

-- congregacoes
create policy publico_ve on public.congregacoes for select to anon
  using (publicada and ativa);
create policy ver on public.congregacoes for select to authenticated
  using ((publicada and ativa) or public.e_presbitero() or public.e_membro(id));
create policy criar on public.congregacoes for insert to authenticated
  with check (public.e_presbitero());
create policy alterar on public.congregacoes for update to authenticated
  using (public.administra(id)) with check (public.administra(id));
create policy apagar on public.congregacoes for delete to authenticated
  using (public.e_presbitero());

-- perfis (não se apaga pelo app: desativa-se)
create policy ver on public.perfis for select to authenticated
  using (id = auth.uid() or public.e_presbitero() or public.administra_perfil(id));
create policy criar on public.perfis for insert to authenticated
  with check ((id = auth.uid() and ativo) or public.e_presbitero());
create policy alterar on public.perfis for update to authenticated
  using (id = auth.uid() or public.e_presbitero())
  with check (id = auth.uid() or public.e_presbitero());

-- vinculos: só o presbítero escreve, e nunca o próprio
create policy ver on public.vinculos for select to authenticated
  using (perfil_id = auth.uid() or public.administra(congregacao_id));
create policy criar on public.vinculos for insert to authenticated
  with check (public.e_presbitero() and perfil_id <> auth.uid());
create policy alterar on public.vinculos for update to authenticated
  using (public.e_presbitero() and perfil_id <> auth.uid())
  with check (public.e_presbitero() and perfil_id <> auth.uid());
create policy apagar on public.vinculos for delete to authenticated
  using (public.e_presbitero() and perfil_id <> auth.uid());

-- avisos
create policy publico_ve on public.avisos for select to anon
  using (publico);
create policy ver on public.avisos for select to authenticated
  using (
    publico
    or public.administra(congregacao_id)
    or (congregacao_id is null and public.tem_papel_em_alguma(destinatarios))
    or (congregacao_id is not null and case
          when cardinality(destinatarios) = 0 then public.e_membro(congregacao_id)
          else public.tem_papel(congregacao_id, destinatarios) end));
create policy criar on public.avisos for insert to authenticated
  with check (public.administra(congregacao_id));
create policy alterar on public.avisos for update to authenticated
  using (public.administra(congregacao_id)) with check (public.administra(congregacao_id));
create policy apagar on public.avisos for delete to authenticated
  using (public.administra(congregacao_id));

-- cultos
create policy publico_ve on public.cultos for select to anon
  using (publico);
create policy ver on public.cultos for select to authenticated
  using (publico or public.e_presbitero() or public.e_membro(congregacao_id));
create policy criar on public.cultos for insert to authenticated
  with check (public.administra(congregacao_id));
create policy alterar on public.cultos for update to authenticated
  using (public.administra(congregacao_id)) with check (public.administra(congregacao_id));
create policy apagar on public.cultos for delete to authenticated
  using (public.administra(congregacao_id));

-- escalas
create policy ver on public.escalas for select to authenticated
  using (public.administra(congregacao_id) or public.participa_escala(id));
create policy criar on public.escalas for insert to authenticated
  with check (public.administra(congregacao_id));
create policy alterar on public.escalas for update to authenticated
  using (public.administra(congregacao_id)) with check (public.administra(congregacao_id));
create policy apagar on public.escalas for delete to authenticated
  using (public.administra(congregacao_id));

-- escala_participantes
create policy ver on public.escala_participantes for select to authenticated
  using (public.administra_escala(escala_id)
         or (perfil_id = auth.uid() and public.participa_escala(escala_id)));
create policy criar on public.escala_participantes for insert to authenticated
  with check (public.administra_escala(escala_id) and public.pode_escalar(escala_id, perfil_id));
create policy alterar on public.escala_participantes for update to authenticated
  using (public.administra_escala(escala_id)
         or (perfil_id = auth.uid() and public.participa_escala(escala_id)))
  with check (public.administra_escala(escala_id)
         or (perfil_id = auth.uid() and public.participa_escala(escala_id)));
create policy apagar on public.escala_participantes for delete to authenticated
  using (public.administra_escala(escala_id));

-- radio_programas
create policy publico_ve on public.radio_programas for select to anon
  using (ativo);
create policy ver on public.radio_programas for select to authenticated
  using (ativo or public.e_presbitero() or public.tem_papel_em_alguma(array['midia']::public.papel[]));
create policy editar on public.radio_programas for all to authenticated
  using (public.e_presbitero() or public.tem_papel_em_alguma(array['midia']::public.papel[]))
  with check (public.e_presbitero() or public.tem_papel_em_alguma(array['midia']::public.papel[]));

-- config_site
create policy publico_ve on public.config_site for select to anon
  using (true);
create policy ver on public.config_site for select to authenticated
  using (true);
create policy editar on public.config_site for all to authenticated
  using (public.e_presbitero() or public.tem_papel_em_alguma(array['midia']::public.papel[]))
  with check (public.e_presbitero() or public.tem_papel_em_alguma(array['midia']::public.papel[]));

-- auditoria: só o presbítero lê; quem escreve é apenas o gatilho
create policy ver on public.auditoria for select to authenticated
  using (public.e_presbitero());
