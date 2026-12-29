-- =====================================================================
-- Atas de reunião e suas digitalizações (foto/PDF da ata em papel).
-- Regra definida pelo dono: só o presbítero e quem escreveu a ata têm acesso.
--   ler (ata e arquivos): presbítero e autor;
--   criar: secretário da congregação ou presbítero;
--   editar, anexar e remover arquivo: autor e presbítero, enquanto não aprovada;
--   aprovar e reabrir: só presbítero; ata aprovada fica travada;
--   apagar ata: só presbítero, e somente se não estiver aprovada.
-- Pastores, pastores de região, outros secretários, obreiros, membros e
-- visitantes não têm acesso. Perfil desativado perde o acesso.
-- =====================================================================

-- ---------- Tabelas ----------
create table public.atas (
  id              uuid primary key default gen_random_uuid(),
  -- restrict: apagar uma congregação não pode levar as atas junto.
  congregacao_id  uuid not null references public.congregacoes (id) on delete restrict,
  titulo          text not null check (length(btrim(titulo)) > 0),
  tipo            text not null check (length(btrim(tipo)) > 0),
  data_reuniao    date not null,
  local           text,
  texto           text,
  participantes   text,
  registrada_por  uuid default auth.uid() references public.perfis (id) on delete set null,
  aprovada        boolean not null default false,
  aprovada_por    uuid references public.perfis (id) on delete set null,
  aprovada_em     timestamptz,
  criado_em       timestamptz not null default now(),
  atualizado_em   timestamptz not null default now()
);
comment on table public.atas is 'Atas de reunião. Só o presbítero e o autor acessam; depois de aprovada, fica travada.';
create index on public.atas (congregacao_id, data_reuniao desc);

create table public.ata_arquivos (
  id               uuid primary key default gen_random_uuid(),
  ata_id           uuid not null references public.atas (id) on delete cascade,
  caminho_storage  text not null unique,
  nome_original    text not null,
  tipo_mime        text not null,
  tamanho_bytes    bigint not null check (tamanho_bytes >= 0),
  enviado_por      uuid default auth.uid() references public.perfis (id) on delete set null,
  criado_em        timestamptz not null default now(),
  atualizado_em    timestamptz not null default now()
);
comment on table public.ata_arquivos is 'Digitalizações anexadas às atas. O arquivo fica no Storage, bucket "atas".';
create index on public.ata_arquivos (ata_id);

-- ---------- Funções de permissão ----------
-- Presbítero, ou o autor da ata com perfil ativo.
create function privado.presbitero_ou_autor(autor uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select privado.e_presbitero() or exists (
    select 1 from public.perfis p
    where p.id = auth.uid() and p.id = autor and p.ativo);
$$;

-- Posso ler esta ata? Com escrever = true, também exige que não esteja aprovada.
create function privado.acessa_ata(ata uuid, escrever boolean) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.atas a
    where a.id = ata and privado.presbitero_ou_autor(a.registrada_por)
      and not (escrever and a.aprovada));
$$;

-- Mesma regra, a partir das pastas do arquivo: <congregacao_id>/<ata_id>/<arquivo>.
-- Compara como texto para que um caminho inválido apenas seja negado.
create function privado.acessa_pasta_ata(pastas text[], escrever boolean) returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce(array_length(pastas, 1) = 2, false) and exists (
    select 1 from public.atas a
    where a.id::text = pastas[2] and a.congregacao_id::text = pastas[1]
      and privado.acessa_ata(a.id, escrever));
$$;

-- O caminho registrado pertence mesmo a esta ata?
create function privado.caminho_da_ata(ata uuid, caminho text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.atas a
    where a.id = ata
      and caminho ~ ('^' || a.congregacao_id::text || '/' || a.id::text || '/[^/]+$'));
$$;

revoke execute on function
  privado.presbitero_ou_autor(uuid), privado.acessa_ata(uuid, boolean),
  privado.acessa_pasta_ata(text[], boolean), privado.caminho_da_ata(uuid, text)
  from public, anon;
grant execute on function
  privado.presbitero_ou_autor(uuid), privado.acessa_ata(uuid, boolean),
  privado.acessa_pasta_ata(text[], boolean), privado.caminho_da_ata(uuid, text)
  to authenticated;

-- ---------- Aprovação e trava ----------
create function public.proteger_ata() returns trigger
language plpgsql set search_path = '' as $$
begin
  if current_user = 'authenticated' then
    if old.aprovada then
      -- Única mudança permitida: o presbítero reabrir, sem alterar o conteúdo.
      if new.aprovada or not privado.e_presbitero()
         or (new.titulo, new.tipo, new.data_reuniao, new.local, new.texto, new.participantes)
            is distinct from
            (old.titulo, old.tipo, old.data_reuniao, old.local, old.texto, old.participantes) then
        raise exception 'Ata aprovada está travada; só o presbítero pode reabrir' using errcode = '42501';
      end if;
    elsif new.aprovada and not privado.e_presbitero() then
      raise exception 'Só o presbítero aprova ata' using errcode = '42501';
    end if;
  end if;
  if new.aprovada and not old.aprovada then
    new.aprovada_por := auth.uid();
    new.aprovada_em := now();
  elsif not new.aprovada then
    new.aprovada_por := null;
    new.aprovada_em := null;
  end if;
  return new;
end $$;
revoke execute on function public.proteger_ata() from public, anon, authenticated;

create trigger proteger before update on public.atas
  for each row execute function public.proteger_ata();

-- ---------- Datas, auditoria e RLS ----------
do $$
declare t text;
begin
  foreach t in array array['atas', 'ata_arquivos']
  loop
    execute format('create trigger carimbar before insert or update on public.%I
                    for each row execute function public.carimbar_datas()', t);
    execute format('create trigger auditar after insert or update or delete on public.%I
                    for each row execute function public.registrar_auditoria()', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('alter table public.%I force row level security', t);
    execute format('revoke all on public.%I from public, anon, authenticated', t);
  end loop;
end $$;

-- ---------- Privilégios ----------
-- Por coluna: autor, aprovação e datas não podem ser informados pelo app.
grant select, delete on public.atas, public.ata_arquivos to authenticated;
grant insert (id, congregacao_id, titulo, tipo, data_reuniao, local, texto, participantes)
  on public.atas to authenticated;
grant update (titulo, tipo, data_reuniao, local, texto, participantes, aprovada)
  on public.atas to authenticated;
grant insert (id, ata_id, caminho_storage, nome_original, tipo_mime, tamanho_bytes)
  on public.ata_arquivos to authenticated;

-- ---------- Políticas ----------
create policy ver on public.atas for select to authenticated
  using (privado.presbitero_ou_autor(registrada_por));
create policy criar on public.atas for insert to authenticated
  with check (privado.e_presbitero()
              or privado.tem_papel(congregacao_id, array['secretario']::public.papel[]));
create policy alterar on public.atas for update to authenticated
  using (privado.presbitero_ou_autor(registrada_por))
  with check (privado.presbitero_ou_autor(registrada_por));
create policy apagar on public.atas for delete to authenticated
  using (privado.e_presbitero() and not aprovada);

create policy ver on public.ata_arquivos for select to authenticated
  using (privado.acessa_ata(ata_id, false));
create policy criar on public.ata_arquivos for insert to authenticated
  with check (privado.acessa_ata(ata_id, true) and privado.caminho_da_ata(ata_id, caminho_storage));
create policy apagar on public.ata_arquivos for delete to authenticated
  using (privado.acessa_ata(ata_id, true));

-- ---------- Storage ----------
-- Bucket privado, até 20 MB por arquivo, só PDF e imagens.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('atas', 'atas', false, 20971520,
        array['application/pdf', 'image/jpeg', 'image/png', 'image/webp', 'image/heic'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- Sem política de update: arquivo não é sobrescrito nem movido (remover e enviar outro).
create policy atas_ver on storage.objects for select to authenticated
  using (bucket_id = 'atas' and privado.acessa_pasta_ata(storage.foldername(name), false));
create policy atas_enviar on storage.objects for insert to authenticated
  with check (bucket_id = 'atas' and privado.acessa_pasta_ata(storage.foldername(name), true));
create policy atas_remover on storage.objects for delete to authenticated
  using (bucket_id = 'atas' and privado.acessa_pasta_ata(storage.foldername(name), true));
