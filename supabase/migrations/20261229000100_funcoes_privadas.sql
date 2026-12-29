-- Fase 1 (ajuste de segurança): tira as funções de permissão do schema "public".
--
-- O Supabase expõe automaticamente pela API (/rest/v1/rpc/...) toda função do
-- schema "public". As funções abaixo só servem para as regras de acesso (RLS) e
-- não precisam ser chamadas diretamente por ninguém. O verificador de segurança
-- do Supabase (Security Advisor) apontou isso como aviso.
--
-- Mover a função de schema não quebra as regras de acesso: as políticas guardam
-- a referência interna da função, não o nome escrito.

create schema if not exists privado;
comment on schema privado is 'Funções internas usadas pelas regras de acesso (RLS). Não é exposto pela API.';

revoke all on schema privado from public;
-- As regras de acesso rodam com o papel de quem faz a consulta, então esses
-- papéis precisam "enxergar" o schema para avaliar as regras.
grant usage on schema privado to anon, authenticated;

alter function public.e_presbitero() set schema privado;
alter function public.tem_papel(uuid, public.papel[]) set schema privado;
alter function public.tem_papel_em_alguma(public.papel[]) set schema privado;
alter function public.e_membro(uuid) set schema privado;
alter function public.administra(uuid) set schema privado;
alter function public.administra_perfil(uuid) set schema privado;
alter function public.administra_escala(uuid) set schema privado;
alter function public.participa_escala(uuid) set schema privado;
alter function public.pode_escalar(uuid, uuid) set schema privado;

-- As funções se chamam pelo nome; atualiza os corpos para o novo schema.
-- (Os corpos são os mesmos da migração da Fase 1, só com "privado." no lugar de "public.")

create or replace function privado.e_presbitero() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.vinculos v join public.perfis p on p.id = v.perfil_id
    where v.perfil_id = auth.uid() and p.ativo and v.papel = 'presbitero');
$$;

create or replace function privado.tem_papel(cong uuid, papeis public.papel[]) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.vinculos v join public.perfis p on p.id = v.perfil_id
    where v.perfil_id = auth.uid() and p.ativo
      and v.congregacao_id = cong and v.papel = any (papeis));
$$;

create or replace function privado.tem_papel_em_alguma(papeis public.papel[]) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.vinculos v join public.perfis p on p.id = v.perfil_id
    where v.perfil_id = auth.uid() and p.ativo
      and (cardinality(papeis) = 0 or v.papel = any (papeis)));
$$;

create or replace function privado.e_membro(cong uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.vinculos v join public.perfis p on p.id = v.perfil_id
    where v.perfil_id = auth.uid() and p.ativo
      and (cong is null or v.congregacao_id = cong));
$$;

create or replace function privado.administra(cong uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select privado.e_presbitero()
      or privado.tem_papel(cong, array['pastor', 'secretario']::public.papel[]);
$$;

create or replace function privado.administra_perfil(alvo uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.vinculos v
    where v.perfil_id = alvo and privado.administra(v.congregacao_id));
$$;

create or replace function privado.administra_escala(escala uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.escalas e
    where e.id = escala and privado.administra(e.congregacao_id));
$$;

create or replace function privado.participa_escala(escala uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select privado.e_membro(null) and exists (
    select 1 from public.escala_participantes ep
    where ep.escala_id = escala and ep.perfil_id = auth.uid());
$$;

create or replace function privado.pode_escalar(escala uuid, alvo uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select privado.e_presbitero() or exists (
    select 1 from public.escalas e join public.vinculos v on v.congregacao_id = e.congregacao_id
    where e.id = escala and v.perfil_id = alvo and privado.administra(e.congregacao_id));
$$;

create or replace function public.proteger_congregacao() returns trigger
language plpgsql set search_path = '' as $$
begin
  if current_user = 'authenticated' and not privado.e_presbitero()
     and (new.id, new.sede, new.ativa) is distinct from (old.id, old.sede, old.ativa) then
    raise exception 'Só o presbítero altera sede/ativa de uma congregação' using errcode = '42501';
  end if;
  return new;
end $$;

create or replace function public.proteger_perfil() returns trigger
language plpgsql set search_path = '' as $$
begin
  if current_user = 'authenticated'
     and new.ativo is distinct from old.ativo
     and (not privado.e_presbitero() or old.id = auth.uid()) then
    raise exception 'Só o presbítero ativa/desativa outra pessoa' using errcode = '42501';
  end if;
  return new;
end $$;

create or replace function public.proteger_participante() returns trigger
language plpgsql set search_path = '' as $$
begin
  if current_user = 'authenticated' and not privado.administra_escala(old.escala_id)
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
