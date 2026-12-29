-- =====================================================================
-- O banco passa a exigir a verificação em 2 etapas (aal2) de quem tem poder
-- administrativo; antes, só a tela exigia.
--   presbítero, pastor e pastor de região: poderes administrativos só em aal2,
--     inclusive os que venham de outra função acumulada (secretário, mídia);
--   secretário e mídia sem essas funções: continuam funcionando em aal1;
--   o que é da própria pessoa (avisos, escalas, confirmação, a própria ata):
--     continua funcionando em aal1.
-- =====================================================================

-- ---------- Funções novas ----------
-- A sessão passou pela verificação em 2 etapas?
create function privado.sessao_forte() returns boolean
language sql stable set search_path = '' as $$
  select coalesce(auth.jwt() ->> 'aal', '') = 'aal2';
$$;

-- A pessoa é presbítero, pastor ou pastor de região (em qualquer lugar)?
create function privado.precisa_2_etapas() returns boolean
language sql stable security definer set search_path = '' as $$
  select privado.tem_papel_em_alguma(array['presbitero', 'pastor']::public.papel[])
      or exists (
        select 1
        from public.vinculos_regiao vr
        join public.regioes r on r.id = vr.regiao_id and r.ativa
        join public.perfis p on p.id = vr.perfil_id and p.ativo
        where vr.perfil_id = auth.uid());
$$;

-- A sessão basta para a pessoa exercer função administrativa?
create function privado.sessao_suficiente() returns boolean
language sql stable set search_path = '' as $$
  select privado.sessao_forte() or not privado.precisa_2_etapas();
$$;

revoke execute on function
  privado.sessao_forte(), privado.precisa_2_etapas(), privado.sessao_suficiente()
  from public, anon;
grant execute on function
  privado.sessao_forte(), privado.precisa_2_etapas(), privado.sessao_suficiente()
  to authenticated;

-- ---------- Funções de permissão ----------
create or replace function privado.e_presbitero() returns boolean
language sql stable security definer set search_path = '' as $$
  select privado.sessao_forte() and exists (
    select 1 from public.vinculos v join public.perfis p on p.id = v.perfil_id
    where v.perfil_id = auth.uid() and p.ativo and v.papel = 'presbitero');
$$;

create or replace function privado.administra(cong uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select privado.e_presbitero()
      or (privado.sessao_suficiente() and (
        privado.tem_papel(cong, array['pastor', 'secretario']::public.papel[])
        or exists (
          select 1
          from public.congregacoes c
          join public.regioes r on r.id = c.regiao_id and r.ativa
          join public.vinculos_regiao vr on vr.regiao_id = r.id
          join public.perfis p on p.id = vr.perfil_id and p.ativo
          where c.id = cong and vr.perfil_id = auth.uid())));
$$;

-- ---------- Políticas que concedem poder por outra função ----------
-- Quem acumula pastor/presbítero com secretário ou mídia não escapa do aal2.
alter policy criar on public.atas
  with check (privado.e_presbitero()
              or (privado.sessao_suficiente()
                  and privado.tem_papel(congregacao_id, array['secretario']::public.papel[])));

alter policy ver on public.radio_programas
  using (ativo or privado.e_presbitero()
         or (privado.sessao_suficiente() and privado.tem_papel_em_alguma(array['midia']::public.papel[])));
alter policy editar on public.radio_programas
  using (privado.e_presbitero()
         or (privado.sessao_suficiente() and privado.tem_papel_em_alguma(array['midia']::public.papel[])))
  with check (privado.e_presbitero()
         or (privado.sessao_suficiente() and privado.tem_papel_em_alguma(array['midia']::public.papel[])));
alter policy editar on public.config_site
  using (privado.e_presbitero()
         or (privado.sessao_suficiente() and privado.tem_papel_em_alguma(array['midia']::public.papel[])))
  with check (privado.e_presbitero()
         or (privado.sessao_suficiente() and privado.tem_papel_em_alguma(array['midia']::public.papel[])));

-- ---------- meu_acesso() ----------
-- "e_presbitero" diz QUEM a pessoa é (mesmo em aal1), para a tela saber pedir o código.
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
    'precisa_2_etapas', privado.precisa_2_etapas(),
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
