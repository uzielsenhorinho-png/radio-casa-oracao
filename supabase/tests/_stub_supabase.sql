-- STUB mínimo do Supabase, só para testar em um Postgres local. NUNCA aplicar no projeto real.
-- Diferenças para o Supabase real: ver README.md.
create role anon nologin;
create role authenticated nologin;
create role service_role nologin bypassrls;
-- Imita o "postgres" do Supabase: não é superusuário, mas ignora RLS. É quem aplica a migração.
create role dono nologin nosuperuser bypassrls;

create schema auth;
create table auth.users (id uuid primary key, email text);
create function auth.uid() returns uuid language sql stable as $$
  select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
$$;
-- Como no Supabase: as declarações (claims) do token da sessão.
create function auth.jwt() returns jsonb language sql stable as $$
  select coalesce(nullif(current_setting('request.jwt.claims', true), ''), '{}')::jsonb
$$;
grant usage on schema auth to anon, authenticated, service_role, dono;
grant select, references on auth.users to dono;

-- No Supabase o "postgres" é dono do banco (e, por isso, administra o schema public).
alter database postgres owner to dono;
grant usage on schema public to anon, authenticated, service_role;
-- Como no Supabase: objetos novos em public nascem abertos para os três papéis.
alter default privileges for role dono in schema public grant all on tables to anon, authenticated, service_role;
alter default privileges for role dono in schema public grant all on sequences to anon, authenticated, service_role;
alter default privileges for role dono in schema public grant all on functions to anon, authenticated, service_role;

-- Storage: só o necessário para testar as políticas (não há envio de arquivo).
create schema storage;
create table storage.buckets (
  id text primary key, name text not null unique, public boolean default false,
  file_size_limit bigint, allowed_mime_types text[]);
create table storage.objects (
  id uuid primary key default gen_random_uuid(),
  bucket_id text references storage.buckets (id), name text, owner uuid, owner_id text,
  created_at timestamptz default now(), unique (bucket_id, name));
-- Mesma lógica do Supabase: devolve as pastas, sem o nome do arquivo.
create function storage.foldername(name text) returns text[] language plpgsql immutable as $$
declare partes text[];
begin
  select string_to_array(name, '/') into partes;
  return partes[1 : array_length(partes, 1) - 1];
end $$;
-- Como no Supabase: privilégios amplos, RLS ligado (não forçado) e o "postgres" cria as políticas.
alter table storage.objects enable row level security;
grant usage on schema storage to anon, authenticated, service_role, dono;
grant all on storage.buckets, storage.objects to anon, authenticated, service_role, dono;
alter table storage.objects owner to dono;
