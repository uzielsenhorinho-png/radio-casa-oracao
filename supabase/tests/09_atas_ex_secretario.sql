-- Atas: o autor só tem acesso enquanto for secretário da congregação da ata.
begin;
\ir _dados.sql
set local search_path = public, extensions;
select plan(45);

-- Cenário: 09 é secretário da A e autor; 08 é secretário da B.
insert into vinculos (perfil_id, congregacao_id, papel) values
  ('00000000-0000-0000-0000-000000000008', 'b0000000-0000-0000-0000-000000000000', 'secretario');

select pg_temp.como('09');
select results_eq($$ insert into atas (id, congregacao_id, titulo, tipo, data_reuniao, texto) values
  ('aa000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000', 'Ata A', 'x', '2027-01-04', 'original')
  returning titulo $$, $$ values ('Ata A') $$, 'secretário cria e recebe a ata de volta');
select isnt_empty($$ update atas set texto = 'revisado' returning 1 $$, 'secretário autor edita');
select lives_ok($$ insert into storage.objects (bucket_id, name) values
  ('atas', 'a0000000-0000-0000-0000-000000000000/aa000000-0000-0000-0000-000000000000/1.pdf') $$,
  'secretário autor envia arquivo');
select lives_ok($$ insert into ata_arquivos (ata_id, caminho_storage, nome_original, tipo_mime, tamanho_bytes) values
  ('aa000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000/aa000000-0000-0000-0000-000000000000/1.pdf', '1', 'application/pdf', 1) $$,
  'secretário autor registra anexo');
select isnt_empty($$ select 1 from atas $$, 'secretário autor lê a ata');
select isnt_empty($$ select 1 from ata_arquivos $$, 'secretário autor lê o anexo');
select isnt_empty($$ select 1 from storage.objects $$, 'secretário autor lê o arquivo');

create function pg_temp.sem_acesso(n text, quem text) returns setof text language plpgsql as $f$
begin
  perform pg_temp.como(n);
  return next is_empty('select 1 from public.atas', quem || ' não lê ata');
  return next is_empty('select 1 from public.ata_arquivos', quem || ' não lê anexos');
  return next is_empty('select 1 from storage.objects', quem || ' não lê arquivos');
  return next is_empty('update public.atas set texto = ''x'' returning 1', quem || ' não edita');
  return next throws_ok($q$ insert into storage.objects (bucket_id, name) values
    ('atas', 'a0000000-0000-0000-0000-000000000000/aa000000-0000-0000-0000-000000000000/2.pdf') $q$,
    '42501', null, quem || ' não envia arquivo');
  return next throws_ok($q$ insert into public.ata_arquivos (ata_id, caminho_storage, nome_original, tipo_mime, tamanho_bytes) values
    ('aa000000-0000-0000-0000-000000000000', 'a0000000-0000-0000-0000-000000000000/aa000000-0000-0000-0000-000000000000/2.pdf', '2', 'application/pdf', 1) $q$,
    '42501', null, quem || ' não registra anexo');
  return next is_empty('delete from public.ata_arquivos returning 1', quem || ' não remove anexo');
  return next is_empty('delete from storage.objects returning 1', quem || ' não remove arquivo');
end $f$;

select pg_temp.sem_acesso('08', 'secretário de outra congregação');

-- Vínculo removido
reset role;
delete from vinculos where perfil_id = '00000000-0000-0000-0000-000000000009';
select pg_temp.sem_acesso('09', 'autor sem vínculo');

-- Papel trocado na mesma congregação
reset role;
insert into vinculos (perfil_id, congregacao_id, papel) values
  ('00000000-0000-0000-0000-000000000009', 'a0000000-0000-0000-0000-000000000000', 'obreiro');
select pg_temp.sem_acesso('09', 'autor que virou obreiro');

-- Secretário só de outra congregação
reset role;
update vinculos set congregacao_id = 'b0000000-0000-0000-0000-000000000000', papel = 'secretario'
  where perfil_id = '00000000-0000-0000-0000-000000000009';
select pg_temp.sem_acesso('09', 'autor transferido para outra secretaria');

-- Presbítero continua com tudo; nada foi alterado pelas tentativas acima
select pg_temp.como('01', 'aal2');
select results_eq($$ select texto from atas $$, $$ values ('revisado') $$, 'presbítero lê a ata do ex-secretário');
select isnt_empty($$ select 1 from ata_arquivos $$, 'presbítero lê o anexo');
select isnt_empty($$ select 1 from storage.objects $$, 'presbítero lê o arquivo');
select isnt_empty($$ update atas set texto = 'do presbítero' returning 1 $$, 'presbítero edita');

-- Voltar a ser secretário devolve o acesso ao autor
reset role;
update vinculos set congregacao_id = 'a0000000-0000-0000-0000-000000000000'
  where perfil_id = '00000000-0000-0000-0000-000000000009';
select pg_temp.como('09');
select isnt_empty($$ select 1 from atas $$, 'de volta à secretaria, o autor lê');

-- Presbítero só com senha, autor sem ser secretário: não tem o acesso de autor
reset role;
update atas set registrada_por = '00000000-0000-0000-0000-000000000001';
select pg_temp.como('01');
select is_empty($$ select 1 from atas $$, 'presbítero aal1 não secretário não lê a ata que escreveu');

select * from finish();
rollback;
