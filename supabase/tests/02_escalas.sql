-- Obreiro só enxerga e só responde a própria escala.
begin;
\ir _dados.sql
set local search_path = public, extensions;
select plan(16);

select pg_temp.como('04');  -- obreiro A1 (está só na Escala A1)
select results_eq($$ select titulo from escalas $$, $$ values ('Escala A1') $$, 'obreiro só vê escala em que está');
select results_eq($$ select perfil_id::text from escala_participantes $$,
  $$ values ('00000000-0000-0000-0000-000000000004') $$, 'obreiro só vê a própria linha');
select lives_ok($$ update escala_participantes set confirmacao = 'confirmado' $$, 'obreiro confirma a própria presença');
select is_empty($$ update escala_participantes set confirmacao = 'recusado'
  where perfil_id = '00000000-0000-0000-0000-000000000005' returning 1 $$, 'obreiro não muda confirmação de outro');
select throws_ok($$ update escala_participantes set funcao = 'pregador' $$, '42501', null, 'obreiro não muda a função');
select throws_ok($$ update escala_participantes set perfil_id = '00000000-0000-0000-0000-000000000005' $$,
  '42501', null, 'obreiro não passa a linha para outro');
select throws_ok($$ update escala_participantes set escala_id = 'e2000000-0000-0000-0000-000000000000' $$,
  '42501', null, 'obreiro não se move para outra escala');
select throws_ok($$ insert into escala_participantes (escala_id, perfil_id) values ('e2000000-0000-0000-0000-000000000000','00000000-0000-0000-0000-000000000004') $$,
  '42501', null, 'obreiro não se inclui em escala');
select is_empty($$ delete from escala_participantes returning 1 $$, 'obreiro não apaga participante');
select is_empty($$ update escalas set titulo = 'x' returning 1 $$, 'obreiro não altera escala');

reset role;
select is((select confirmacao from escala_participantes where perfil_id::text like '%05' and escala_id::text like 'e1%'),
  'pendente', 'confirmação do outro continua intacta');
select ok((select respondido_em is not null from escala_participantes where perfil_id::text like '%04'),
  'data da resposta registrada');

select pg_temp.como('06');  -- obreiro B
select results_eq($$ select titulo from escalas $$, $$ values ('Escala B') $$, 'obreiro B não vê escalas da A');

select pg_temp.como('08', 'aal2');  -- logado sem vínculo
select is_empty($$ select 1 from escalas $$, 'sem vínculo não vê escalas');

reset role;
update perfis set ativo = false where id::text like '%04';
select pg_temp.como('04');
select is_empty($$ select 1 from escalas $$, 'perfil desativado perde acesso às escalas');
select is_empty($$ select 1 from avisos where not publico $$, 'perfil desativado perde acesso aos avisos internos');

select * from finish();
rollback;
