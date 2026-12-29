-- Isolamento entre a congregação A e a B.
begin;
\ir _dados.sql
set local search_path = public, extensions;
select plan(27);

select pg_temp.como('02', 'aal2');  -- pastor A
select is_empty($$ select 1 from avisos where titulo = 'B interno' $$, 'pastor A não lê aviso da B');
select is_empty($$ select 1 from cultos where titulo = 'Reunião interna B' $$, 'pastor A não lê agenda interna da B');
select is_empty($$ select 1 from escalas where congregacao_id::text like 'b%' $$, 'pastor A não lê escala da B');
select is_empty($$ select 1 from escala_participantes where escala_id::text like 'eb%' $$, 'pastor A não lê participantes da B');
select is_empty($$ select 1 from vinculos where congregacao_id::text like 'b%' $$, 'pastor A não lê vínculos da B');
select is_empty($$ select 1 from perfis where nome in ('Pessoa 03', 'Pessoa 06') $$, 'pastor A não lê perfis da B');
select is_empty($$ select 1 from congregacoes where nome = 'Congregação B' $$, 'pastor A não vê a B não publicada');
select throws_ok($$ insert into avisos (congregacao_id, titulo, texto) values ('b0000000-0000-0000-0000-000000000000','x','x') $$,
  '42501', null, 'pastor A não cria aviso na B');
select throws_ok($$ insert into avisos (titulo, texto) values ('x','x') $$, '42501', null, 'pastor A não cria aviso geral');
select throws_ok($$ update avisos set congregacao_id = 'b0000000-0000-0000-0000-000000000000' where titulo = 'A interno' $$,
  '42501', null, 'pastor A não move aviso para a B');
select is_empty($$ update avisos set titulo = 'invadido' where titulo in ('B interno','geral interno') returning 1 $$,
  'pastor A não altera aviso da B nem geral');
select is_empty($$ delete from escalas where congregacao_id::text like 'b%' returning 1 $$, 'pastor A não apaga escala da B');
select throws_ok($$ insert into escalas (congregacao_id, titulo, data) values ('b0000000-0000-0000-0000-000000000000','x','2027-02-01') $$,
  '42501', null, 'pastor A não cria escala na B');
select throws_ok($$ insert into escala_participantes (escala_id, perfil_id) values ('eb000000-0000-0000-0000-000000000000','00000000-0000-0000-0000-000000000004') $$,
  '42501', null, 'pastor A não inclui gente em escala da B');
select throws_ok($$ insert into escala_participantes (escala_id, perfil_id) values ('e1000000-0000-0000-0000-000000000000','00000000-0000-0000-0000-000000000006') $$,
  '42501', null, 'pastor A não escala pessoa de outra congregação');
select is_empty($$ update congregacoes set nome = 'x' where id::text like 'b%' returning 1 $$, 'pastor A não altera a B');
select lives_ok($$ insert into avisos (congregacao_id, titulo, texto) values ('a0000000-0000-0000-0000-000000000000','novo','x') $$,
  'pastor A cria aviso na própria');
select lives_ok($$ insert into escala_participantes (escala_id, perfil_id) values ('e2000000-0000-0000-0000-000000000000','00000000-0000-0000-0000-000000000004') $$,
  'pastor A escala obreiro da própria');
select lives_ok($$ update congregacoes set endereco = 'Rua 1' where id::text like 'a%' $$, 'pastor A altera endereço da própria');
select throws_ok($$ update congregacoes set sede = false where id::text like 'a%' $$, '42501', null, 'pastor A não muda "sede"');

select pg_temp.como('09');  -- secretário A
select lives_ok($$ insert into cultos (congregacao_id, titulo, data, hora) values ('a0000000-0000-0000-0000-000000000000','Vigília','2027-03-01','22:00') $$,
  'secretário A cria evento na própria');
select throws_ok($$ insert into cultos (congregacao_id, titulo, data, hora) values ('b0000000-0000-0000-0000-000000000000','x','2027-03-01','22:00') $$,
  '42501', null, 'secretário A não cria evento na B');

select pg_temp.como('10');  -- membro A
select results_eq($$ select titulo from avisos order by titulo collate "C" $$,
  $$ values ('A interno'), ('A publico'), ('geral interno'), ('novo') $$, 'membro A vê só os avisos que são dele');
select throws_ok($$ insert into avisos (congregacao_id, titulo, texto) values ('a0000000-0000-0000-0000-000000000000','x','x') $$,
  '42501', null, 'membro não cria aviso');

select pg_temp.como('01', 'aal2');  -- presbítero
select is((select count(*) from escalas)::int, 3, 'presbítero vê escalas de todas');
select is((select count(*) from congregacoes)::int, 2, 'presbítero vê todas as congregações');
select lives_ok($$ insert into avisos (titulo, texto) values ('do presbítero','x') $$, 'presbítero cria aviso geral');

select * from finish();
rollback;
