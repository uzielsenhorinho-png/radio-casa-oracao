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
grant usage on schema auth to anon, authenticated, service_role, dono;
grant select, references on auth.users to dono;

-- No Supabase o "postgres" é dono do banco (e, por isso, administra o schema public).
alter database postgres owner to dono;
grant usage on schema public to anon, authenticated, service_role;
-- Como no Supabase: objetos novos em public nascem abertos para os três papéis.
alter default privileges for role dono in schema public grant all on tables to anon, authenticated, service_role;
alter default privileges for role dono in schema public grant all on sequences to anon, authenticated, service_role;
alter default privileges for role dono in schema public grant all on functions to anon, authenticated, service_role;
