-- Auditoria imutável e ninguém se promove.
begin;
\ir _dados.sql
set local search_path = public, extensions;
select plan(24);

-- Promoção indevida
select pg_temp.como('08', 'aal2');  -- logado sem vínculo
select throws_ok($$ insert into vinculos (perfil_id, congregacao_id, papel) values ('00000000-0000-0000-0000-000000000008','a0000000-0000-0000-0000-000000000000','presbitero') $$,
  '42501', null, 'sem vínculo não se promove');
select is_empty($$ select 1 from avisos where not publico $$, 'sem vínculo não lê avisos internos');
select pg_temp.como('04');
select is_empty($$ update vinculos set papel = 'presbitero' returning 1 $$, 'obreiro não altera o próprio vínculo');
select is_empty($$ delete from vinculos returning 1 $$, 'obreiro não apaga vínculo');
select throws_ok($$ update perfis set ativo = false where id = '00000000-0000-0000-0000-000000000004' $$,
  '42501', null, 'ninguém muda o próprio "ativo"');
select lives_ok($$ update perfis set nome = 'Novo nome' where id = '00000000-0000-0000-0000-000000000004' $$, 'pessoa altera o próprio nome');
select pg_temp.como('02', 'aal2');
select throws_ok($$ insert into vinculos (perfil_id, congregacao_id, papel) values ('00000000-0000-0000-0000-000000000002','a0000000-0000-0000-0000-000000000000','presbitero') $$,
  '42501', null, 'pastor não se promove');
select throws_ok($$ insert into vinculos (perfil_id, congregacao_id, papel) values ('00000000-0000-0000-0000-000000000008','a0000000-0000-0000-0000-000000000000','obreiro') $$,
  '42501', null, 'pastor não cria vínculos (só o presbítero)');
select pg_temp.como('11');  -- conta nova
select throws_ok($$ insert into perfis (id, nome) values ('00000000-0000-0000-0000-000000000099','falso') $$,
  '42501', null, 'não cria perfil em nome de outro');
select lives_ok($$ insert into perfis (id, nome) values ('00000000-0000-0000-0000-000000000011','Eu') $$, 'cria o próprio perfil');
select pg_temp.como('01', 'aal2');
select throws_ok($$ insert into vinculos (perfil_id, congregacao_id, papel) values ('00000000-0000-0000-0000-000000000001','b0000000-0000-0000-0000-000000000000','pastor') $$,
  '42501', null, 'nem o presbítero insere o próprio vínculo');
select lives_ok($$ insert into vinculos (perfil_id, congregacao_id, papel) values ('00000000-0000-0000-0000-000000000008','a0000000-0000-0000-0000-000000000000','obreiro') $$,
  'presbítero cria vínculo de outra pessoa');

-- Auditoria
select isnt_empty($$ select 1 from auditoria where tabela = 'vinculos' and acao = 'INSERT'
  and usuario_id = '00000000-0000-0000-0000-000000000001' $$, 'inserção registrada com o autor');
select lives_ok($$ update avisos set titulo = 'mudou' where titulo = 'A interno' $$, 'presbítero altera aviso');
select isnt_empty($$ select 1 from auditoria where acao = 'UPDATE' and antes->>'titulo' = 'A interno' and depois->>'titulo' = 'mudou' $$,
  'alteração registrada com antes e depois');
select lives_ok($$ delete from avisos where titulo = 'mudou' $$, 'presbítero apaga aviso');
select isnt_empty($$ select 1 from auditoria where acao = 'DELETE' and antes->>'titulo' = 'mudou' and depois is null $$,
  'exclusão registrada');
select throws_ok($$ update auditoria set acao = 'x' $$, '42501', null, 'presbítero não altera auditoria');
select throws_ok($$ delete from auditoria $$, '42501', null, 'presbítero não apaga auditoria');
select throws_ok($$ insert into auditoria (tabela, acao) values ('x','x') $$, '42501', null, 'presbítero não forja auditoria');
select pg_temp.como('02', 'aal2');
select is_empty($$ select 1 from auditoria $$, 'pastor não lê auditoria');

reset role;
set local role service_role;
select throws_ok($$ delete from auditoria $$, '42501', null, 'service_role não apaga auditoria');
reset role;
set local role dono;
select throws_ok($$ update auditoria set acao = 'x' $$, '42501', null, 'nem o dono da tabela altera (gatilho)');
select throws_ok($$ truncate auditoria $$, '42501', null, 'nem o dono esvazia (gatilho)');
reset role;

select * from finish();
rollback;
