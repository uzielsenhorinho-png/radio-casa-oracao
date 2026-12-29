-- Chave geral das 2 etapas: desligada, a senha basta; religada, volta a exigir aal2.
begin;
-- Guarda o valor que a migração deixa, antes de o cenário ligar a exigência.
create temp table padrao as select valor from privado.configuracoes where chave = 'exigir_2_etapas';
\ir _dados.sql
set local search_path = public, extensions;
select plan(20);

select is((select valor from padrao), 'false'::jsonb, 'a migração deixa a exigência desligada');

-- ===== Desligada =====
update privado.configuracoes set valor = 'false' where chave = 'exigir_2_etapas';
select pg_temp.como('01');
select lives_ok($$ insert into congregacoes (nome, cidade) values ('Nova', 'x') $$, 'desligada: presbítero aal1 cria congregação');
select isnt_empty($$ select 1 from auditoria $$, 'desligada: presbítero aal1 lê auditoria');
select is(meu_acesso() ->> 'precisa_2_etapas', 'false', 'desligada: presbítero não precisa de 2 etapas');
select is(meu_acesso() ->> 'exige_2_etapas', 'false', 'desligada: meu_acesso informa a chave');
select pg_temp.como('02');
select lives_ok($$ insert into avisos (congregacao_id, titulo, texto) values ('a0000000-0000-0000-0000-000000000000', 'x', 'x') $$,
  'desligada: pastor aal1 cria aviso');
select throws_ok($$ insert into avisos (congregacao_id, titulo, texto) values ('b0000000-0000-0000-0000-000000000000', 'x', 'x') $$,
  '42501', null, 'desligada: pastor continua sem poder em outra congregação');
select pg_temp.como('04');
select is_empty($$ select 1 from auditoria $$, 'desligada: obreiro continua sem ler auditoria');

-- ===== Ninguém da API lê ou mexe na chave =====
select pg_temp.como('01', 'aal2');
select throws_ok('select 1 from privado.configuracoes', '42501', null, 'authenticated não lê a chave');
select throws_ok($$ update privado.configuracoes set valor = 'false' $$, '42501', null, 'authenticated não altera a chave');
select throws_ok('delete from privado.configuracoes', '42501', null, 'authenticated não apaga a chave');
select throws_ok($$ insert into privado.configuracoes (chave, valor) values ('x', 'false') $$, '42501', null, 'authenticated não insere');
select pg_temp.anonimo();
select throws_ok('select 1 from privado.configuracoes', '42501', null, 'anon não lê a chave');
select throws_ok($$ update privado.configuracoes set valor = 'false' $$, '42501', null, 'anon não altera a chave');
select throws_ok('select privado.exige_2_etapas()', '42501', null, 'anon não chama exige_2_etapas');

-- ===== Religada com o comando documentado =====
reset role;
update privado.configuracoes set valor='true' where chave='exigir_2_etapas';
select pg_temp.como('01');
select throws_ok($$ insert into congregacoes (nome, cidade) values ('Outra', 'x') $$, '42501', null, 'religada: presbítero aal1 barrado');
select is_empty($$ select 1 from auditoria $$, 'religada: presbítero aal1 não lê auditoria');
select is(meu_acesso() ->> 'precisa_2_etapas', 'true', 'religada: presbítero precisa de 2 etapas');

-- ===== Sem a linha, falha do lado seguro =====
reset role;
delete from privado.configuracoes;
select pg_temp.como('01');
select is(meu_acesso() ->> 'exige_2_etapas', 'true', 'sem a linha, a exigência vale');
select is_empty($$ select 1 from auditoria $$, 'sem a linha, presbítero aal1 não lê auditoria');

select * from finish();
rollback;
