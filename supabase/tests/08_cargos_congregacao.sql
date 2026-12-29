-- Cada congregação tem a própria lista de cargos, a partir dos modelos.
begin;
\ir _dados.sql
set local search_path = public, extensions;
select plan(31);

-- Cargo da B com id fixo (o pastor A não o enxerga, então não dá para buscar pelo nome).
insert into cargos (id, congregacao_id, nome) values
  ('cb000000-0000-0000-0000-000000000000', 'b0000000-0000-0000-0000-000000000000', 'Só da B');

select results_eq($$ select nome from cargos where congregacao_id = 'a0000000-0000-0000-0000-000000000000' order by nome $$,
  $$ values ('Conselheira'), ('Ministro de louvor'), ('Portaria'), ('Tesouraria') $$,
  'congregação recebe os modelos');

-- ===== Pastor A =====
select pg_temp.como('02', 'aal2');
select lives_ok($$ insert into cargos (congregacao_id, nome) values ('a0000000-0000-0000-0000-000000000000', 'Som') $$,
  'pastor A cria cargo na A');
select throws_ok($$ insert into cargos (congregacao_id, nome) values ('b0000000-0000-0000-0000-000000000000', 'Som') $$,
  '42501', null, 'pastor A não cria cargo na B');
select throws_ok($$ insert into cargos (congregacao_id, nome) values ('a0000000-0000-0000-0000-000000000000', ' SOM ') $$,
  '23505', null, 'nome não se repete na mesma congregação, ignorando maiúsculas');
select isnt_empty($$ update cargos set nome = 'Mesa de som' where nome = 'Som' returning 1 $$, 'pastor A altera cargo da A');
select throws_ok($$ update cargos set congregacao_id = 'b0000000-0000-0000-0000-000000000000' where nome = 'Mesa de som' $$,
  '42501', null, 'cargo não muda de congregação');
select is_empty($$ select 1 from cargos where congregacao_id = 'b0000000-0000-0000-0000-000000000000' $$, 'pastor A não lê a lista da B');
select throws_ok($$ insert into pessoa_cargos (perfil_id, congregacao_id, cargo_id) values
  ('00000000-0000-0000-0000-000000000004', 'a0000000-0000-0000-0000-000000000000', 'cb000000-0000-0000-0000-000000000000') $$,
  '42501', null, 'pastor A não atribui cargo da B a pessoa na A');
select lives_ok($$ insert into pessoa_cargos (perfil_id, congregacao_id, cargo_id)
  select '00000000-0000-0000-0000-000000000004', congregacao_id, id from cargos where nome = 'Mesa de som' $$,
  'pastor A atribui cargo da A');
select throws_ok($$ delete from cargos where nome = 'Mesa de som' $$, '23503', null, 'cargo em uso não é apagado');
select isnt_empty($$ delete from cargos where nome = 'Portaria' returning 1 $$, 'pastor A apaga cargo sem uso da A');
select is_empty($$ update cargos_modelo set nome = 'x' returning 1 $$, 'pastor não altera modelo');
select throws_ok($$ insert into cargos_modelo (nome) values ('x') $$, '42501', null, 'pastor não cria modelo');

-- Só senha não basta para quem precisa de 2 etapas
select pg_temp.como('02');
select throws_ok($$ insert into cargos (congregacao_id, nome) values ('a0000000-0000-0000-0000-000000000000', 'x') $$,
  '42501', null, 'pastor aal1 não cria cargo');

-- ===== Obreiro =====
select pg_temp.como('04');
select isnt_empty($$ select 1 from cargos where nome = 'Mesa de som' $$, 'obreiro lê a lista da própria congregação');
select is_empty($$ select 1 from cargos where congregacao_id <> 'a0000000-0000-0000-0000-000000000000' $$, 'obreiro não lê outra lista');
select throws_ok($$ insert into cargos (congregacao_id, nome) values ('a0000000-0000-0000-0000-000000000000', 'x') $$,
  '42501', null, 'obreiro não cria cargo');
select is_empty($$ update cargos set nome = 'x' returning 1 $$, 'obreiro não altera cargo');
select is_empty($$ delete from cargos returning 1 $$, 'obreiro não apaga cargo');
select throws_ok($$ insert into cargos_modelo (nome) values ('x') $$, '42501', null, 'obreiro não cria modelo');
select is_empty($$ delete from cargos_modelo returning 1 $$, 'obreiro não apaga modelo');
select is((select count(*) from cargos_modelo)::int, 4, 'autenticado lê os modelos');

-- ===== Presbítero =====
select pg_temp.como('01', 'aal2');
select lives_ok($$ insert into cargos (congregacao_id, nome) values ('b0000000-0000-0000-0000-000000000000', 'Recepção') $$,
  'presbítero cria cargo em qualquer congregação');
select lives_ok($$ insert into cargos_modelo (nome) values ('Zeladoria') $$, 'presbítero cria modelo');
select isnt_empty($$ update cargos_modelo set ativo = false where nome = 'Tesouraria' returning 1 $$, 'presbítero altera modelo');
select lives_ok($$ insert into congregacoes (id, nome, cidade) values ('d0000000-0000-0000-0000-000000000000', 'D', 'x') $$,
  'presbítero cria congregação');
select results_eq($$ select nome from cargos where congregacao_id = 'd0000000-0000-0000-0000-000000000000' order by nome $$,
  $$ values ('Conselheira'), ('Ministro de louvor'), ('Portaria'), ('Zeladoria') $$,
  'congregação nova recebe só os modelos ativos');
select isnt_empty($$ select 1 from auditoria where tabela = 'cargos_modelo' and acao = 'UPDATE' $$, 'modelos são auditados');

-- ===== Regras que valem até para quem ignora o RLS =====
reset role;
set local role service_role;
select throws_ok($$ insert into public.pessoa_cargos (perfil_id, congregacao_id, cargo_id) values
  ('00000000-0000-0000-0000-000000000005', 'a0000000-0000-0000-0000-000000000000', 'cb000000-0000-0000-0000-000000000000') $$,
  '23503', null, 'service_role não atribui cargo de outra congregação');
reset role;
select lives_ok($$ delete from congregacoes where nome = 'Congregação A' $$,
  'apagar a congregação leva os cargos e as atribuições');

select pg_temp.anonimo();
select throws_ok('select 1 from cargos_modelo', '42501', null, 'anon não lê modelos');

select * from finish();
rollback;
