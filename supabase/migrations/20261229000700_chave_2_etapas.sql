-- =====================================================================
-- Chave para ligar e desligar a exigência da verificação em 2 etapas.
-- Fica DESLIGADA por decisão do dono (temporária, fase de testes): com ela
-- desligada, presbítero e pastores administram só com a senha.
--
-- Para RELIGAR, rodar no SQL Editor:
--   update privado.configuracoes set valor='true' where chave='exigir_2_etapas';
--
-- Para desligar de novo, o mesmo comando com valor='false'.
-- =====================================================================

-- O schema privado não é exposto pela API. Sem políticas: só o dono (postgres) lê e altera.
create table privado.configuracoes (
  chave text primary key,
  valor jsonb not null,
  atualizado_em timestamptz not null default now()
);
revoke all on privado.configuracoes from public, anon, authenticated;
alter table privado.configuracoes enable row level security;
alter table privado.configuracoes force row level security;

create function privado.marcar_configuracao() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.atualizado_em := now();
  return new;
end $$;
revoke execute on function privado.marcar_configuracao() from public, anon;
create trigger marcar_atualizacao before update on privado.configuracoes
  for each row execute function privado.marcar_configuracao();

insert into privado.configuracoes (chave, valor) values ('exigir_2_etapas', 'false');

-- Só o valor false desliga; sem a linha (ou com outro valor), a exigência vale.
create function privado.exige_2_etapas() returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce(
    (select c.valor is distinct from 'false'::jsonb
     from privado.configuracoes c where c.chave = 'exigir_2_etapas'),
    true);
$$;
revoke execute on function privado.exige_2_etapas() from public, anon;
grant execute on function privado.exige_2_etapas() to authenticated;

-- A sessão basta? (com a exigência desligada, só a senha vale)
create or replace function privado.sessao_forte() returns boolean
language sql stable set search_path = '' as $$
  select not privado.exige_2_etapas() or coalesce(auth.jwt() ->> 'aal', '') = 'aal2';
$$;

-- ---------- meu_acesso() ----------
-- "precisa_2_etapas": esta pessoa precisa do código agora. "exige_2_etapas": a chave geral.
create or replace function public.meu_acesso() returns jsonb
language sql stable security definer set search_path = '' as $$
  with eu as (
    select p.id, p.nome, p.ativo from (select auth.uid() as uid) s
    left join public.perfis p on p.id = s.uid
  )
  select jsonb_build_object(
    'nome', eu.nome,
    'ativo', coalesce(eu.ativo, false),
    'aal', coalesce(auth.jwt() ->> 'aal', 'aal1'),
    'precisa_2_etapas', privado.exige_2_etapas() and privado.precisa_2_etapas(),
    'exige_2_etapas', privado.exige_2_etapas(),
    'e_presbitero', privado.tem_papel_em_alguma(array['presbitero']::public.papel[]),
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
