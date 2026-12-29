-- Cenário comum dos testes (cada arquivo de teste desfaz tudo no final).
-- Pessoas: 01 presbítero, 02 pastor A, 03 pastor B, 04 obreiro A1, 05 obreiro A2,
--          06 obreiro B, 07 mídia, 08 sem vínculo, 09 secretário A, 10 membro A.
insert into auth.users (id)
  select ('00000000-0000-0000-0000-0000000000' || lpad(n::text, 2, '0'))::uuid
  from generate_series(1, 11) n;
insert into public.perfis (id, nome)
  select id, 'Pessoa ' || right(id::text, 2) from auth.users where right(id::text, 2) <> '11';
insert into public.congregacoes (id, nome, cidade, sede, publicada) values
  ('a0000000-0000-0000-0000-000000000000', 'Congregação A', 'Cidade A', true, true),
  ('b0000000-0000-0000-0000-000000000000', 'Congregação B', 'Cidade B', false, false);
insert into public.vinculos (perfil_id, congregacao_id, papel)
  select ('00000000-0000-0000-0000-0000000000' || p)::uuid,
         (c || '0000000-0000-0000-0000-000000000000')::uuid, papel::public.papel
  from (values ('01','a','presbitero'), ('02','a','pastor'), ('03','b','pastor'),
               ('04','a','obreiro'), ('05','a','obreiro'), ('06','b','obreiro'),
               ('07','a','midia'), ('09','a','secretario'), ('10','a','membro')) t(p, c, papel);
insert into public.avisos (congregacao_id, titulo, texto, destinatarios, publico) values
  ('a0000000-0000-0000-0000-000000000000', 'A interno', 'x', '{}', false),
  ('b0000000-0000-0000-0000-000000000000', 'B interno', 'x', '{}', false),
  (null, 'geral interno', 'x', '{}', false),
  (null, 'geral pastores', 'x', '{pastor}', false),
  ('a0000000-0000-0000-0000-000000000000', 'A publico', 'x', '{}', true);
insert into public.cultos (congregacao_id, titulo, dia_semana, hora, publico) values
  ('a0000000-0000-0000-0000-000000000000', 'Culto público A', 0, '19:00', true),
  ('b0000000-0000-0000-0000-000000000000', 'Reunião interna B', 3, '20:00', false);
insert into public.escalas (id, congregacao_id, titulo, data) values
  ('e1000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'Escala A1', '2027-01-03'),
  ('e2000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'Escala A2', '2027-01-10'),
  ('eb000000-0000-0000-0000-000000000000', 'b0000000-0000-0000-0000-000000000000', 'Escala B', '2027-01-03');
insert into public.escala_participantes (escala_id, perfil_id, funcao) values
  ('e1000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000004', 'porta'),
  ('e1000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000005', 'som'),
  ('e2000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000005', 'som'),
  ('eb000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000006', 'porta');
insert into public.radio_programas (titulo, dia_semana, hora_inicio, ativo) values
  ('No ar', 1, '08:00', true), ('Rascunho', 2, '08:00', false);
insert into public.config_site (chave, valor) values ('cor', '"azul"');

-- Os testes provam o isolamento com a exigência das 2 etapas LIGADA (a 10 testa desligada).
update privado.configuracoes set valor = 'true' where chave = 'exigir_2_etapas';

-- Atalho: passar a agir como a pessoa NN (somente dentro da transação do teste).
-- nivel: 'aal1' = só senha; 'aal2' = passou pela verificação em 2 etapas.
create function pg_temp.como(n text, nivel text default 'aal1') returns void language sql as $$
  select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000' || n, true),
         set_config('request.jwt.claims', jsonb_build_object('aal', nivel)::text, true),
         set_config('role', 'authenticated', true);
$$;
create function pg_temp.anonimo() returns void language sql as $$
  select set_config('request.jwt.claim.sub', '', true),
         set_config('request.jwt.claims', '', true), set_config('role', 'anon', true);
$$;
