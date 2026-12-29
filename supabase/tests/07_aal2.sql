-- O banco exige a verificação em 2 etapas (aal2) para poderes administrativos.
begin;
\ir _dados.sql
set local search_path = public, extensions;
select plan(57);

-- Cenário: A na região Norte; 08 é o pastor da região; atas da A e uma escrita pelo presbítero.
insert into regioes (id, nome) values ('10000000-0000-0000-0000-000000000000', 'Norte');
update congregacoes set regiao_id = '10000000-0000-0000-0000-000000000000' where nome = 'Congregação A';
insert into vinculos_regiao (perfil_id, regiao_id) values
  ('00000000-0000-0000-0000-000000000008', '10000000-0000-0000-0000-000000000000');
insert into atas (id, congregacao_id, titulo, tipo, data_reuniao, registrada_por) values
  ('ab000000-0000-0000-0000-000000000000', 'b0000000-0000-0000-0000-000000000000', 'Ata B', 'x', '2027-01-05', null),
  ('ac000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'Ata do presbítero', 'x', '2027-01-06',
   '00000000-0000-0000-0000-000000000001');
-- O acesso de autor exige vínculo de secretário na congregação da ata.
insert into vinculos (perfil_id, congregacao_id, papel) values
  ('00000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000000', 'secretario');

-- ===== Presbítero só com senha =====
select pg_temp.como('01');
select throws_ok($$ insert into congregacoes (nome, cidade) values ('Nova', 'x') $$, '42501', null, 'presbítero aal1 não cria congregação');
select is_empty($$ select 1 from auditoria $$, 'presbítero aal1 não lê auditoria');
select is_empty($$ update atas set aprovada = true where titulo = 'Ata B' returning 1 $$, 'presbítero aal1 não aprova ata');
select throws_ok($$ update atas set aprovada = true where titulo = 'Ata do presbítero' $$, '42501', null,
  'presbítero aal1 não aprova nem a ata que ele escreveu');
select isnt_empty($$ update atas set texto = 'ok' where titulo = 'Ata do presbítero' returning 1 $$, 'presbítero aal1 edita a própria ata');
select is_empty($$ select 1 from atas where titulo = 'Ata B' $$, 'presbítero aal1 não lê ata alheia');
select throws_ok($$ insert into vinculos (perfil_id, congregacao_id, papel) values
  ('00000000-0000-0000-0000-000000000008', 'a0000000-0000-0000-0000-000000000000', 'obreiro') $$,
  '42501', null, 'presbítero aal1 não cria vínculo');
select throws_ok($$ insert into vinculos_regiao (perfil_id, regiao_id) values
  ('00000000-0000-0000-0000-000000000004', '10000000-0000-0000-0000-000000000000') $$,
  '42501', null, 'presbítero aal1 não cria vínculo de região');
select throws_ok($$ insert into regioes (nome) values ('x') $$, '42501', null, 'presbítero aal1 não cria região');
select throws_ok($$ insert into cargos (congregacao_id, nome) values ('a0000000-0000-0000-0000-000000000000', 'x') $$, '42501', null, 'presbítero aal1 não cria cargo');
select throws_ok($$ insert into avisos (titulo, texto) values ('x', 'x') $$, '42501', null, 'presbítero aal1 não cria aviso geral');
select is_empty($$ select 1 from escalas $$, 'presbítero aal1 não lê escalas de outros');
select is_empty($$ update perfis set ativo = false where id = '00000000-0000-0000-0000-000000000004' returning 1 $$,
  'presbítero aal1 não desativa ninguém');
select is_empty($$ update config_site set valor = '"x"' returning 1 $$, 'presbítero aal1 não altera o site');
select is(meu_acesso() - 'congregacoes' - 'regioes' - 'cargos',
  '{"nome":"Pessoa 01","ativo":true,"aal":"aal1","precisa_2_etapas":true,"exige_2_etapas":true,"e_presbitero":true}'::jsonb,
  'meu_acesso: presbítero aal1 é reconhecido e precisa de 2 etapas');

-- Token sem o claim "aal" vale como só senha
select set_config('request.jwt.claims', '', true);
select is_empty($$ select 1 from auditoria $$, 'sem claim aal não lê auditoria');
select is(meu_acesso() ->> 'aal', 'aal1', 'meu_acesso trata token sem aal como aal1');

-- ===== Presbítero com 2 etapas =====
select pg_temp.como('01', 'aal2');
select lives_ok($$ insert into congregacoes (nome, cidade) values ('Nova', 'x') $$, 'presbítero aal2 cria congregação');
select isnt_empty($$ select 1 from auditoria $$, 'presbítero aal2 lê auditoria');
select isnt_empty($$ update atas set aprovada = true where titulo = 'Ata B' returning 1 $$, 'presbítero aal2 aprova ata');
select lives_ok($$ insert into vinculos (perfil_id, congregacao_id, papel) values
  ('00000000-0000-0000-0000-000000000008', 'a0000000-0000-0000-0000-000000000000', 'membro') $$,
  'presbítero aal2 cria vínculo');
select is(meu_acesso() ->> 'aal', 'aal2', 'meu_acesso informa aal2');

-- ===== Pastor =====
select pg_temp.como('02');
select throws_ok($$ insert into escalas (congregacao_id, titulo, data) values ('a0000000-0000-0000-0000-000000000000', 'x', '2027-02-01') $$,
  '42501', null, 'pastor aal1 não cria escala');
select throws_ok($$ insert into avisos (congregacao_id, titulo, texto) values ('a0000000-0000-0000-0000-000000000000', 'x', 'x') $$,
  '42501', null, 'pastor aal1 não cria aviso');
select is_empty($$ select 1 from vinculos where perfil_id <> '00000000-0000-0000-0000-000000000002' $$, 'pastor aal1 não lê vínculos alheios');
select is_empty($$ select 1 from perfis where id <> '00000000-0000-0000-0000-000000000002' $$, 'pastor aal1 não lê perfis alheios');
select is_empty($$ select 1 from escalas $$, 'pastor aal1 não lê escala em que não está');
select isnt_empty($$ select 1 from avisos where titulo = 'geral pastores' $$, 'pastor aal1 lê os avisos destinados a ele');
select is(meu_acesso() ->> 'precisa_2_etapas', 'true', 'meu_acesso: pastor precisa de 2 etapas');
select pg_temp.como('02', 'aal2');
select lives_ok($$ insert into escalas (congregacao_id, titulo, data) values ('a0000000-0000-0000-0000-000000000000', 'x', '2027-02-01') $$,
  'pastor aal2 cria escala');
select lives_ok($$ insert into avisos (congregacao_id, titulo, texto) values ('a0000000-0000-0000-0000-000000000000', 'x', 'x') $$,
  'pastor aal2 cria aviso');

-- ===== Pastor de região =====
select pg_temp.como('08');
select throws_ok($$ insert into avisos (congregacao_id, titulo, texto) values ('a0000000-0000-0000-0000-000000000000', 'x', 'x') $$,
  '42501', null, 'pastor de região aal1 não cria aviso');
select is_empty($$ update congregacoes set endereco = 'x' where nome = 'Congregação A' returning 1 $$,
  'pastor de região aal1 não altera congregação');
select is(meu_acesso() ->> 'precisa_2_etapas', 'true', 'meu_acesso: pastor de região precisa de 2 etapas');
select pg_temp.como('08', 'aal2');
select lives_ok($$ insert into avisos (congregacao_id, titulo, texto) values ('a0000000-0000-0000-0000-000000000000', 'r', 'x') $$,
  'pastor de região aal2 cria aviso');

-- ===== O que é da própria pessoa continua em aal1 =====
select pg_temp.como('04');
select isnt_empty($$ update escala_participantes set confirmacao = 'confirmado' returning 1 $$, 'obreiro aal1 confirma a própria escala');
select is(meu_acesso() ->> 'precisa_2_etapas', 'false', 'meu_acesso: obreiro não precisa de 2 etapas');

-- ===== Secretário (sem função de pastor/presbítero) não depende de aal2 =====
select pg_temp.como('09');
select lives_ok($$ insert into atas (id, congregacao_id, titulo, tipo, data_reuniao) values
  ('aa000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'Ata A', 'x', '2027-01-04') $$,
  'secretário aal1 cria ata');
select isnt_empty($$ update atas set texto = 'revisado' where titulo = 'Ata A' returning 1 $$, 'autor aal1 edita a própria ata');
select lives_ok($$ insert into avisos (congregacao_id, titulo, texto) values ('a0000000-0000-0000-0000-000000000000', 's', 'x') $$,
  'secretário aal1 cria aviso na própria');
select throws_ok($$ insert into avisos (congregacao_id, titulo, texto) values ('b0000000-0000-0000-0000-000000000000', 's', 'x') $$,
  '42501', null, 'secretário não cria aviso em outra congregação');
select is_empty($$ select 1 from auditoria $$, 'secretário não lê auditoria');
select is(meu_acesso() ->> 'precisa_2_etapas', 'false', 'meu_acesso: secretário não precisa de 2 etapas');

-- Mídia sem função de pastor/presbítero também não depende de aal2
select pg_temp.como('07');
select isnt_empty($$ update config_site set valor = '"verde"' returning 1 $$, 'mídia aal1 altera o site');

-- ===== Acumular secretário ou mídia não contorna o aal2 =====
reset role;
insert into vinculos (perfil_id, congregacao_id, papel) values
  ('00000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000000', 'secretario'),
  ('00000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000000', 'midia'),
  ('00000000-0000-0000-0000-000000000008', 'a0000000-0000-0000-0000-000000000000', 'secretario');
select pg_temp.como('02');
select throws_ok($$ insert into avisos (congregacao_id, titulo, texto) values ('a0000000-0000-0000-0000-000000000000', 'x', 'x') $$,
  '42501', null, 'pastor+secretário aal1 não cria aviso');
select throws_ok($$ insert into atas (congregacao_id, titulo, tipo, data_reuniao) values ('a0000000-0000-0000-0000-000000000000', 'x', 'x', '2027-01-04') $$,
  '42501', null, 'pastor+secretário aal1 não cria ata');
select is_empty($$ update config_site set valor = '"x"' returning 1 $$, 'pastor+mídia aal1 não altera o site');
select throws_ok($$ insert into radio_programas (titulo, dia_semana, hora_inicio) values ('x', 1, '10:00') $$,
  '42501', null, 'pastor+mídia aal1 não cria programa');
select is_empty($$ select 1 from radio_programas where not ativo $$, 'pastor+mídia aal1 não vê rascunhos');
select pg_temp.como('08');
select throws_ok($$ insert into avisos (congregacao_id, titulo, texto) values ('a0000000-0000-0000-0000-000000000000', 'x', 'x') $$,
  '42501', null, 'pastor de região+secretário aal1 não cria aviso');
select pg_temp.como('02', 'aal2');
select lives_ok($$ insert into atas (congregacao_id, titulo, tipo, data_reuniao) values ('a0000000-0000-0000-0000-000000000000', 'y', 'x', '2027-01-04') $$,
  'pastor+secretário aal2 cria ata');
select isnt_empty($$ update config_site set valor = '"y"' returning 1 $$, 'pastor+mídia aal2 altera o site');

-- Desativado não ganha nada nem com 2 etapas
reset role;
update perfis set ativo = false where id = '00000000-0000-0000-0000-000000000001';
select pg_temp.como('01', 'aal2');
select is_empty($$ select 1 from auditoria $$, 'presbítero desativado não lê auditoria');
select is(meu_acesso() ->> 'precisa_2_etapas', 'false', 'meu_acesso: desativado não é pedido código');

select pg_temp.anonimo();
select throws_ok('select privado.sessao_forte()', '42501', null, 'anon não chama sessao_forte');
select throws_ok('select privado.precisa_2_etapas()', '42501', null, 'anon não chama precisa_2_etapas');
select throws_ok('select privado.sessao_suficiente()', '42501', null, 'anon não chama sessao_suficiente');

select * from finish();
rollback;
