-- Regiões, pastor de região, cargos e meu_acesso().
begin;
\ir _dados.sql
set local search_path = public, extensions;
select plan(43);

-- Cenário extra: A e C (não publicada) na região Norte; B na região Sul.
-- 08 (sem vínculo em congregação) é o pastor da região Norte.
insert into regioes (id, nome, ativa) values
  ('10000000-0000-0000-0000-000000000000', 'Norte', true),
  ('20000000-0000-0000-0000-000000000000', 'Sul', true),
  ('30000000-0000-0000-0000-000000000000', 'Desativada', false);
update congregacoes set regiao_id = '10000000-0000-0000-0000-000000000000' where nome = 'Congregação A';
update congregacoes set regiao_id = '20000000-0000-0000-0000-000000000000' where nome = 'Congregação B';
insert into congregacoes (id, nome, cidade, publicada, regiao_id) values
  ('c0000000-0000-0000-0000-000000000000', 'Congregação C', 'Cidade C', false, '10000000-0000-0000-0000-000000000000');
insert into cultos (congregacao_id, titulo, dia_semana, hora) values
  ('c0000000-0000-0000-0000-000000000000', 'Interno C', 2, '20:00');
insert into vinculos_regiao (perfil_id, regiao_id) values
  ('00000000-0000-0000-0000-000000000008', '10000000-0000-0000-0000-000000000000');

-- Pastor de região: administra a sua região
select pg_temp.como('08', 'aal2');
select isnt_empty($$ select 1 from congregacoes where nome = 'Congregação C' $$, 'pastor de região vê congregação não publicada da região');
select isnt_empty($$ update congregacoes set endereco = 'Rua 9' where nome = 'Congregação C' returning 1 $$, 'altera congregação da região');
select isnt_empty($$ update cultos set titulo = 'Interno C novo' where titulo = 'Interno C' returning 1 $$, 'altera agenda interna da região');
select lives_ok($$ insert into avisos (congregacao_id, titulo, texto) values ('a0000000-0000-0000-0000-000000000000','regional','x') $$, 'cria aviso na região');
select lives_ok($$ insert into escalas (congregacao_id, titulo, data) values ('c0000000-0000-0000-0000-000000000000','x','2027-02-01') $$, 'cria escala na região');
-- ... e não a de outra
select is_empty($$ select 1 from congregacoes where nome = 'Congregação B' $$, 'não vê congregação não publicada de outra região');
select is_empty($$ update congregacoes set endereco = 'x' where nome = 'Congregação B' returning 1 $$, 'não altera congregação de outra região');
select is_empty($$ select 1 from escalas where congregacao_id::text like 'b%' $$, 'não lê escala de outra região');
select is_empty($$ select 1 from cultos where titulo = 'Reunião interna B' $$, 'não lê agenda de outra região');
select throws_ok($$ insert into avisos (congregacao_id, titulo, texto) values ('b0000000-0000-0000-0000-000000000000','x','x') $$,
  '42501', null, 'não cria aviso em outra região');
select throws_ok($$ insert into avisos (titulo, texto) values ('x','x') $$, '42501', null, 'não cria aviso geral');
-- não se promove
select throws_ok($$ insert into vinculos_regiao (perfil_id, regiao_id) values ('00000000-0000-0000-0000-000000000008','20000000-0000-0000-0000-000000000000') $$,
  '42501', null, 'não cria o próprio vínculo de região');
select throws_ok($$ insert into vinculos_regiao (perfil_id, regiao_id) values ('00000000-0000-0000-0000-000000000004','10000000-0000-0000-0000-000000000000') $$,
  '42501', null, 'não cria vínculo de região para outro');
select throws_ok($$ insert into vinculos (perfil_id, congregacao_id, papel) values ('00000000-0000-0000-0000-000000000008','a0000000-0000-0000-0000-000000000000','presbitero') $$,
  '42501', null, 'não se promove a presbítero');
select throws_ok($$ update congregacoes set regiao_id = '20000000-0000-0000-0000-000000000000' where nome = 'Congregação A' $$,
  '42501', null, 'não muda a região de uma congregação');

select pg_temp.como('03', 'aal2');  -- pastor B
select throws_ok($$ update congregacoes set regiao_id = '10000000-0000-0000-0000-000000000000' where nome = 'Congregação B' $$,
  '42501', null, 'pastor não muda a própria região');

-- Pastor não edita cargos de outra congregação, nem regiões
select pg_temp.como('02', 'aal2');
select throws_ok($$ insert into cargos (congregacao_id, nome) values ('b0000000-0000-0000-0000-000000000000', 'x') $$, '42501', null, 'pastor não cria cargo em outra congregação');
select is_empty($$ update cargos set nome = 'x' where congregacao_id = 'b0000000-0000-0000-0000-000000000000' returning 1 $$, 'pastor não altera cargo de outra');
select is_empty($$ delete from cargos where congregacao_id = 'b0000000-0000-0000-0000-000000000000' returning 1 $$, 'pastor não apaga cargo de outra');
select throws_ok($$ insert into regioes (nome) values ('x') $$, '42501', null, 'pastor não cria região');
select is_empty($$ update regioes set nome = 'x' returning 1 $$, 'pastor não altera região');
select is_empty($$ delete from regioes returning 1 $$, 'pastor não apaga região');
select is((select count(*) from cargos)::int, 4, 'pastor lê só os cargos da própria congregação');

-- Atribuição de cargos
reset role;  -- o pastor A não enxerga a lista da B
select set_config('teste.portaria_b', id::text, true) from cargos
  where nome = 'Portaria' and congregacao_id = 'b0000000-0000-0000-0000-000000000000';
select pg_temp.como('02', 'aal2');
select lives_ok($$ insert into pessoa_cargos (perfil_id, congregacao_id, cargo_id)
  select '00000000-0000-0000-0000-000000000004', 'a0000000-0000-0000-0000-000000000000', id from cargos where nome = 'Portaria' and congregacao_id = 'a0000000-0000-0000-0000-000000000000' $$,
  'pastor atribui cargo na própria congregação');
select throws_ok($$ insert into pessoa_cargos (perfil_id, congregacao_id, cargo_id)
  values ('00000000-0000-0000-0000-000000000006', 'b0000000-0000-0000-0000-000000000000', current_setting('teste.portaria_b')::uuid) $$,
  '42501', null, 'pastor não atribui cargo em outra congregação');
select throws_ok($$ insert into pessoa_cargos (perfil_id, congregacao_id, cargo_id)
  select '00000000-0000-0000-0000-000000000006', 'a0000000-0000-0000-0000-000000000000', id from cargos where nome = 'Portaria' and congregacao_id = 'a0000000-0000-0000-0000-000000000000' $$,
  '42501', null, 'pastor não dá cargo a quem não é da congregação');
select pg_temp.como('08', 'aal2');
select lives_ok($$ insert into pessoa_cargos (perfil_id, congregacao_id, cargo_id)
  select '00000000-0000-0000-0000-000000000005', 'a0000000-0000-0000-0000-000000000000', id from cargos where nome = 'Conselheira' and congregacao_id = 'a0000000-0000-0000-0000-000000000000' $$,
  'pastor de região atribui cargo na região');

select pg_temp.como('04');
select is((select count(*) from pessoa_cargos)::int, 1, 'pessoa lê só os próprios cargos');
select is_empty($$ delete from pessoa_cargos returning 1 $$, 'pessoa não remove cargo');
select throws_ok($$ insert into pessoa_cargos (perfil_id, congregacao_id, cargo_id)
  select '00000000-0000-0000-0000-000000000004', 'a0000000-0000-0000-0000-000000000000', id from cargos where nome = 'Tesouraria' and congregacao_id = 'a0000000-0000-0000-0000-000000000000' $$,
  '42501', null, 'pessoa não se atribui cargo');
select pg_temp.como('02', 'aal2');
select is((select count(*) from pessoa_cargos)::int, 2, 'administrador lê os cargos da congregação');
select pg_temp.como('03', 'aal2');
select is_empty($$ select 1 from pessoa_cargos $$, 'pastor de outra congregação não lê');

-- meu_acesso
select pg_temp.como('04');
select is(meu_acesso(), jsonb_build_object(
    'nome', 'Pessoa 04', 'ativo', true, 'e_presbitero', false,
    'aal', 'aal1', 'precisa_2_etapas', false, 'exige_2_etapas', true,
    'congregacoes', '[{"congregacao_id":"a0000000-0000-0000-0000-000000000000","congregacao_nome":"Congregação A","papel":"obreiro"}]'::jsonb,
    'regioes', '[]'::jsonb,
    'cargos', (select jsonb_build_array(jsonb_build_object('cargo_id', id, 'cargo_nome', nome,
                 'congregacao_id', 'a0000000-0000-0000-0000-000000000000', 'congregacao_nome', 'Congregação A'))
               from cargos where nome = 'Portaria' and congregacao_id = 'a0000000-0000-0000-0000-000000000000')),
  'meu_acesso devolve exatamente os dados do próprio usuário');
select pg_temp.como('08', 'aal2');
select is(meu_acesso() -> 'regioes', '[{"regiao_id":"10000000-0000-0000-0000-000000000000","regiao_nome":"Norte"}]'::jsonb,
  'meu_acesso lista a região do pastor');
select pg_temp.como('01', 'aal2');
select is(meu_acesso() ->> 'e_presbitero', 'true', 'meu_acesso marca o presbítero');
select throws_ok($$ insert into vinculos_regiao (perfil_id, regiao_id) values ('00000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000000') $$,
  '42501', null, 'presbítero não cria o próprio vínculo de região');

select pg_temp.anonimo();
select throws_ok('select public.meu_acesso()', '42501', null, 'anon não chama meu_acesso');
select results_eq($$ select nome from regioes order by nome $$, $$ values ('Norte'), ('Sul') $$, 'anon lê só nomes de regiões ativas');
select throws_ok('select ativa from regioes', '42501', null, 'anon não lê outras colunas da região');
select throws_ok('select 1 from cargos', '42501', null, 'anon não lê cargos');

-- Região desativada ou perfil inativo tiram o poder
reset role;
update regioes set ativa = false where nome = 'Norte';
select pg_temp.como('08', 'aal2');
select is_empty($$ update congregacoes set endereco = 'y' where nome in ('Congregação A', 'Congregação C') returning 1 $$,
  'região desativada não dá poder');
reset role;
update regioes set ativa = true where nome = 'Norte';
update perfis set ativo = false where id = '00000000-0000-0000-0000-000000000008';
select pg_temp.como('08', 'aal2');
select is_empty($$ update congregacoes set endereco = 'y' where nome in ('Congregação A', 'Congregação C') returning 1 $$,
  'pastor de região inativo não administra');
select is(meu_acesso() -> 'regioes', '[]'::jsonb, 'perfil inativo não recebe listas');

select * from finish();
rollback;
