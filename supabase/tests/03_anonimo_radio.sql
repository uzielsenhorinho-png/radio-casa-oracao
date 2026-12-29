-- Visitante sem login e edição da rádio/site.
begin;
\ir _dados.sql
set local search_path = public, extensions;
select plan(22);

select pg_temp.anonimo();
select results_eq($$ select titulo from avisos $$, $$ values ('A publico') $$, 'anon não lê avisos internos');
select results_eq($$ select titulo from cultos $$, $$ values ('Culto público A') $$, 'anon só vê agenda pública');
select results_eq($$ select nome from congregacoes $$, $$ values ('Congregação A') $$, 'anon só vê congregação publicada');
select results_eq($$ select titulo from radio_programas $$, $$ values ('No ar') $$, 'anon só vê programa ativo');
select is((select count(*) from config_site)::int, 1, 'anon lê a configuração pública');
select throws_ok('select 1 from perfis', '42501', null, 'anon não lê perfis');
select throws_ok('select 1 from vinculos', '42501', null, 'anon não lê vínculos');
select throws_ok('select 1 from escalas', '42501', null, 'anon não lê escalas');
select throws_ok('select 1 from escala_participantes', '42501', null, 'anon não lê participantes');
select throws_ok('select 1 from auditoria', '42501', null, 'anon não lê auditoria');
select throws_ok($$ insert into avisos (titulo, texto, publico) values ('x','x',true) $$, '42501', null, 'anon não escreve aviso');
select throws_ok($$ update config_site set valor = '"x"' $$, '42501', null, 'anon não altera o site');
select throws_ok('select privado.e_presbitero()', '42501', null, 'anon não executa funções internas');

select pg_temp.como('02', 'aal2');  -- pastor não é mídia
select throws_ok($$ insert into radio_programas (titulo, dia_semana, hora_inicio) values ('x',1,'10:00') $$,
  '42501', null, 'pastor não cria programa de rádio');
select is_empty($$ update config_site set valor = '"x"' returning 1 $$, 'pastor não altera o site');

select pg_temp.como('07');  -- mídia
select lives_ok($$ insert into radio_programas (titulo, dia_semana, hora_inicio) values ('Novo',1,'10:00') $$, 'mídia cria programa');
select isnt_empty($$ update config_site set valor = '"verde"' returning 1 $$, 'mídia altera o site');
select is((select count(*) from radio_programas)::int, 3, 'mídia vê também os rascunhos');
select throws_ok($$ insert into avisos (congregacao_id, titulo, texto) values ('a0000000-0000-0000-0000-000000000000','x','x') $$,
  '42501', null, 'mídia não cria aviso');
select is_empty($$ select 1 from escalas $$, 'mídia não vê escalas');
reset role;
select is_empty($$ select tablename from pg_tables t join pg_class c on c.oid = format('public.%I', t.tablename)::regclass
  where schemaname = 'public' and not (c.relrowsecurity and c.relforcerowsecurity) $$, 'todas as tabelas com RLS forçado');

select is_empty($$ select proname from pg_proc where pronamespace = 'public'::regnamespace
  and has_function_privilege('anon', oid, 'execute') $$, 'anon não executa nenhuma função de public');

select * from finish();
rollback;
