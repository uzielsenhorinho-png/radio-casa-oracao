-- Atas de reunião: só presbítero e autor; aprovação, trava e arquivos no Storage.
begin;
\ir _dados.sql
set local search_path = public, extensions;
select plan(79);

-- Cenário: A na região Norte; 08 é o pastor da região; 09 e 05 são secretários da A.
insert into regioes (id, nome) values ('10000000-0000-0000-0000-000000000000', 'Norte');
update congregacoes set regiao_id = '10000000-0000-0000-0000-000000000000' where nome = 'Congregação A';
insert into vinculos_regiao (perfil_id, regiao_id) values
  ('00000000-0000-0000-0000-000000000008', '10000000-0000-0000-0000-000000000000');
insert into vinculos (perfil_id, congregacao_id, papel) values
  ('00000000-0000-0000-0000-000000000005', 'a0000000-0000-0000-0000-000000000000', 'secretario');
insert into atas (id, congregacao_id, titulo, tipo, data_reuniao) values
  ('ab000000-0000-0000-0000-000000000000', 'b0000000-0000-0000-0000-000000000000', 'Ata B', 'assembleia', '2027-01-05');
insert into storage.objects (bucket_id, name) values
  ('atas', 'b0000000-0000-0000-0000-000000000000/ab000000-0000-0000-0000-000000000000/b.pdf');

select results_eq($$ select public, file_size_limit from storage.buckets where id = 'atas' $$,
  $$ values (false, 20971520::bigint) $$, 'bucket privado com limite de 20 MB');

-- Quem não pode criar
select pg_temp.como('02', 'aal2');
select throws_ok($$ insert into atas (congregacao_id, titulo, tipo, data_reuniao) values
  ('a0000000-0000-0000-0000-000000000000', 'x', 'x', '2027-01-04') $$, '42501', null, 'pastor não cria ata');
select pg_temp.como('08', 'aal2');
select throws_ok($$ insert into atas (congregacao_id, titulo, tipo, data_reuniao) values
  ('a0000000-0000-0000-0000-000000000000', 'x', 'x', '2027-01-04') $$, '42501', null, 'pastor de região não cria ata');

-- Autor (secretário 09) cria, anexa e edita
select pg_temp.como('09');
select lives_ok($$ insert into atas (id, congregacao_id, titulo, tipo, data_reuniao, texto) values
  ('aa000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'Ata A', 'reunião de obreiros', '2027-01-04', 'original') $$,
  'secretário cria ata');
select results_eq($$ select titulo, registrada_por from atas $$,
  $$ values ('Ata A', '00000000-0000-0000-0000-000000000009'::uuid) $$, 'autor lê só a própria ata');
select throws_ok($$ update atas set registrada_por = '00000000-0000-0000-0000-000000000005' $$,
  '42501', null, 'autor da ata não pode ser trocado');
select throws_ok($$ insert into atas (congregacao_id, titulo, tipo, data_reuniao, registrada_por) values
  ('a0000000-0000-0000-0000-000000000000', 'x', 'x', '2027-01-04', '00000000-0000-0000-0000-000000000002') $$,
  '42501', null, 'não informa outro autor');
select throws_ok($$ insert into atas (congregacao_id, titulo, tipo, data_reuniao, aprovada) values
  ('a0000000-0000-0000-0000-000000000000', 'x', 'x', '2027-01-04', true) $$,
  '42501', null, 'não cria ata já aprovada');
select throws_ok($$ insert into atas (congregacao_id, titulo, tipo, data_reuniao) values
  ('b0000000-0000-0000-0000-000000000000', 'x', 'x', '2027-01-04') $$,
  '42501', null, 'secretário não cria ata em outra congregação');
select lives_ok($$ insert into storage.objects (bucket_id, name) values
  ('atas', 'a0000000-0000-0000-0000-000000000000/aa000000-0000-0000-0000-000000000000/1.pdf') $$,
  'autor envia arquivo no caminho certo');
select is((select count(*) from storage.objects)::int, 1, 'autor lê só o arquivo da própria ata');
select throws_ok($$ insert into storage.objects (bucket_id, name) values
  ('atas', 'b0000000-0000-0000-0000-000000000000/aa000000-0000-0000-0000-000000000000/x.pdf') $$,
  '42501', null, 'congregação errada no caminho é negada');
select throws_ok($$ insert into storage.objects (bucket_id, name) values
  ('atas', 'a0000000-0000-0000-0000-000000000000/ab000000-0000-0000-0000-000000000000/x.pdf') $$,
  '42501', null, 'ata alheia no caminho é negada');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('atas', 'solto.pdf') $$,
  '42501', null, 'arquivo sem pasta é negado');
select throws_ok($$ insert into storage.objects (bucket_id, name) values
  ('atas', 'a0000000-0000-0000-0000-000000000000/aa000000-0000-0000-0000-000000000000/sub/x.pdf') $$,
  '42501', null, 'subpasta é negada');
select lives_ok($$ insert into ata_arquivos (ata_id, caminho_storage, nome_original, tipo_mime, tamanho_bytes) values
  ('aa000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000/aa000000-0000-0000-0000-000000000000/1.pdf', 'ata.pdf', 'application/pdf', 10) $$,
  'autor registra o arquivo');
select throws_ok($$ insert into ata_arquivos (ata_id, caminho_storage, nome_original, tipo_mime, tamanho_bytes) values
  ('aa000000-0000-0000-0000-000000000000', 'b0000000-0000-0000-0000-000000000000/ab000000-0000-0000-0000-000000000000/b.pdf', 'b.pdf', 'application/pdf', 10) $$,
  '42501', null, 'registro não aponta para arquivo de outra ata');
select isnt_empty($$ update atas set texto = 'revisado' where titulo = 'Ata A' returning 1 $$, 'autor edita a própria');
select throws_ok($$ update atas set aprovada = true where titulo = 'Ata A' $$, '42501', null, 'autor não aprova');
select is_empty($$ delete from atas returning 1 $$, 'autor não apaga ata');

-- Ninguém mais lê: pastor, pastor de região, outro secretário, obreiro, membro
create function pg_temp.sem_acesso(n text, quem text) returns setof text language plpgsql as $f$
begin
  perform pg_temp.como(n, 'aal2');
  return next is_empty('select 1 from public.atas', quem || ' não lê ata');
  return next is_empty('select 1 from public.ata_arquivos', quem || ' não lê anexos');
  return next is_empty('select 1 from storage.objects', quem || ' não lê arquivos');
  return next is_empty('update public.atas set texto = ''x'' returning 1', quem || ' não edita');
  return next is_empty('delete from storage.objects returning 1', quem || ' não remove arquivo');
  return next throws_ok($q$ insert into storage.objects (bucket_id, name) values
    ('atas', 'a0000000-0000-0000-0000-000000000000/aa000000-0000-0000-0000-000000000000/n.pdf') $q$,
    '42501', null, quem || ' não envia arquivo');
end $f$;
select pg_temp.sem_acesso('02', 'pastor da congregação');
select pg_temp.sem_acesso('08', 'pastor de região');
select pg_temp.sem_acesso('05', 'outro secretário da congregação');
select pg_temp.sem_acesso('04', 'obreiro');
select pg_temp.sem_acesso('10', 'membro');

-- Presbítero lê tudo e aprova
select pg_temp.como('01', 'aal2');
select results_eq($$ select titulo from atas order by titulo $$, $$ values ('Ata A'), ('Ata B') $$, 'presbítero lê todas');
select is((select count(*) from storage.objects)::int, 2, 'presbítero lê todos os arquivos');
select isnt_empty($$ update atas set aprovada = true where titulo = 'Ata A' returning 1 $$, 'presbítero aprova');
select results_eq($$ select aprovada_por, aprovada_em is not null from atas where titulo = 'Ata A' $$,
  $$ values ('00000000-0000-0000-0000-000000000001'::uuid, true) $$, 'registra quem aprovou e quando');
select throws_ok($$ update atas set texto = 'x' where titulo = 'Ata A' $$, '42501', null, 'presbítero não edita sem reabrir');
select throws_ok($$ update atas set aprovada = false, texto = 'x' where titulo = 'Ata A' $$, '42501', null, 'reabrir não altera o conteúdo junto');
select is_empty($$ delete from atas where titulo = 'Ata A' returning 1 $$, 'presbítero não apaga ata aprovada');

-- Ata aprovada: travada para o autor
select pg_temp.como('09');
select throws_ok($$ update atas set titulo = 'x' where titulo = 'Ata A' $$, '42501', null, 'autor não edita ata aprovada');
select throws_ok($$ update atas set aprovada = false where titulo = 'Ata A' $$, '42501', null, 'autor não reabre');
select is_empty($$ delete from ata_arquivos returning 1 $$, 'não remove anexo de ata aprovada');
select is_empty($$ delete from storage.objects returning 1 $$, 'não remove arquivo de ata aprovada');
select throws_ok($$ insert into storage.objects (bucket_id, name) values
  ('atas', 'a0000000-0000-0000-0000-000000000000/aa000000-0000-0000-0000-000000000000/2.pdf') $$,
  '42501', null, 'não envia arquivo em ata aprovada');
select throws_ok($$ insert into ata_arquivos (ata_id, caminho_storage, nome_original, tipo_mime, tamanho_bytes) values
  ('aa000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000/aa000000-0000-0000-0000-000000000000/2.pdf', '2', 'application/pdf', 1) $$,
  '42501', null, 'não registra anexo em ata aprovada');
select isnt_empty($$ select 1 from storage.objects $$, 'ata aprovada continua legível pelo autor');

-- Presbítero reabre
select pg_temp.como('01', 'aal2');
select isnt_empty($$ update atas set aprovada = false where titulo = 'Ata A' returning 1 $$, 'presbítero reabre');
select results_eq($$ select aprovada_por, aprovada_em from atas where titulo = 'Ata A' $$,
  $$ values (null::uuid, null::timestamptz) $$, 'reabrir limpa a aprovação');
select pg_temp.como('09');
select isnt_empty($$ update atas set texto = 'corrigido' where titulo = 'Ata A' returning 1 $$, 'reaberta volta a ser editável');
select isnt_empty($$ delete from storage.objects returning 1 $$, 'autor remove arquivo de ata reaberta');
select isnt_empty($$ delete from ata_arquivos returning 1 $$, 'autor remove anexo de ata reaberta');

-- Autor desativado perde o acesso
reset role;
update perfis set ativo = false where id = '00000000-0000-0000-0000-000000000009';
select pg_temp.como('09');
select is_empty($$ select 1 from atas $$, 'autor inativo não lê');

-- Anônimo
select pg_temp.anonimo();
select throws_ok('select 1 from atas', '42501', null, 'anon não lê atas');
select throws_ok('select 1 from ata_arquivos', '42501', null, 'anon não lê anexos');
select is_empty($$ select 1 from storage.objects $$, 'anon não lê arquivos');
select throws_ok($$ insert into storage.objects (bucket_id, name) values
  ('atas', 'b0000000-0000-0000-0000-000000000000/ab000000-0000-0000-0000-000000000000/z.pdf') $$,
  '42501', null, 'anon não envia arquivo');
select is_empty($$ delete from storage.objects returning 1 $$, 'anon não remove arquivo');
select throws_ok($$ select privado.acessa_ata('ab000000-0000-0000-0000-000000000000', false) $$,
  '42501', null, 'anon não chama as funções de ata');

-- Presbítero apaga; fica na auditoria
select pg_temp.como('01', 'aal2');
select isnt_empty($$ delete from atas where titulo = 'Ata B' returning 1 $$, 'presbítero apaga ata');
select isnt_empty($$ select 1 from auditoria where tabela = 'atas' and acao = 'DELETE' $$, 'exclusão fica na auditoria');
select isnt_empty($$ select 1 from auditoria where tabela = 'ata_arquivos' and acao = 'DELETE' $$, 'anexo removido fica na auditoria');

select * from finish();
rollback;
