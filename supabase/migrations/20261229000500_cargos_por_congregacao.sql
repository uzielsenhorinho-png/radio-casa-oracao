-- =====================================================================
-- Cada congregação tem a sua própria lista de cargos.
--   cargos_modelo: lista que toda congregação nova recebe (presbítero edita);
--   cargos: agora pertencem a uma congregação; quem a administra edita.
-- Cargo continua sem dar permissão nenhuma.
-- =====================================================================

-- ---------- Modelos ----------
create table public.cargos_modelo (
  id             uuid primary key default gen_random_uuid(),
  nome           text not null check (length(btrim(nome)) > 0),
  descricao      text,
  ativo          boolean not null default true,
  criado_em      timestamptz not null default now(),
  atualizado_em  timestamptz not null default now()
);
comment on table public.cargos_modelo is 'Cargos copiados para cada congregação nova. Mudar aqui não altera as listas já criadas.';
create unique index cargos_modelo_nome_unico on public.cargos_modelo (lower(btrim(nome)));

create trigger carimbar before insert or update on public.cargos_modelo
  for each row execute function public.carimbar_datas();
create trigger auditar after insert or update or delete on public.cargos_modelo
  for each row execute function public.registrar_auditoria();
alter table public.cargos_modelo enable row level security;
alter table public.cargos_modelo force row level security;
revoke all on public.cargos_modelo from public, anon, authenticated;
grant select, insert, update, delete on public.cargos_modelo to authenticated;

create policy ver on public.cargos_modelo for select to authenticated
  using (true);
create policy editar on public.cargos_modelo for all to authenticated
  using (privado.e_presbitero()) with check (privado.e_presbitero());

-- ---------- Cargos por congregação ----------
alter table public.cargos
  add column congregacao_id uuid references public.congregacoes (id) on delete cascade;
alter table public.cargos drop constraint cargos_nome_key;
create unique index cargos_nome_unico on public.cargos (congregacao_id, lower(btrim(nome)));
comment on table public.cargos is 'Funções da igreja, uma lista por congregação. Não dá permissão nenhuma: permissões vêm do tipo "papel".';

-- ---------- Migração dos cargos globais ----------
-- Viram modelos; cada congregação existente recebe a sua cópia; quem já tinha
-- um cargo passa a apontar para a cópia da própria congregação. Nada se perde.
insert into public.cargos_modelo (nome, descricao, ativo)
  select nome, descricao, ativo from public.cargos where congregacao_id is null
  on conflict do nothing;

insert into public.cargos (congregacao_id, nome, descricao, ativo)
  select c.id, m.nome, m.descricao, m.ativo
  from public.congregacoes c cross join public.cargos_modelo m
  on conflict do nothing;

update public.pessoa_cargos pc set cargo_id = novo.id
  from public.cargos antigo, public.cargos novo
  where antigo.id = pc.cargo_id and antigo.congregacao_id is null
    and novo.congregacao_id = pc.congregacao_id
    and lower(btrim(novo.nome)) = lower(btrim(antigo.nome));

delete from public.cargos where congregacao_id is null;
alter table public.cargos alter column congregacao_id set not null;

-- ---------- O cargo atribuído é da mesma congregação ----------
-- Chave composta: vale para todos, inclusive service_role. Sem "on delete":
-- cargo em uso não é apagado, mas apagar a congregação leva os dois juntos.
alter table public.cargos add constraint cargos_id_congregacao_key unique (id, congregacao_id);
alter table public.pessoa_cargos drop constraint pessoa_cargos_cargo_id_fkey;
alter table public.pessoa_cargos add constraint pessoa_cargos_cargo_congregacao_fkey
  foreign key (cargo_id, congregacao_id) references public.cargos (id, congregacao_id);

-- ---------- Congregação nova recebe os modelos ----------
create function public.copiar_cargos_modelo() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.cargos (congregacao_id, nome, descricao)
    select new.id, m.nome, m.descricao from public.cargos_modelo m where m.ativo
    on conflict do nothing;
  return null;
end $$;
revoke execute on function public.copiar_cargos_modelo() from public, anon, authenticated;
create trigger copiar_cargos after insert on public.congregacoes
  for each row execute function public.copiar_cargos_modelo();

-- ---------- Acesso ----------
-- O cargo não muda de congregação.
revoke update on public.cargos from authenticated;
grant update (nome, descricao, ativo) on public.cargos to authenticated;

alter policy ver on public.cargos
  using (privado.e_membro(congregacao_id) or privado.administra(congregacao_id));
alter policy editar on public.cargos
  using (privado.administra(congregacao_id)) with check (privado.administra(congregacao_id));

alter policy criar on public.pessoa_cargos
  with check (privado.administra(congregacao_id)
              and privado.pode_receber_cargo(congregacao_id, perfil_id)
              and exists (select 1 from public.cargos c
                          where c.id = cargo_id and c.ativo
                            and c.congregacao_id = pessoa_cargos.congregacao_id));

-- meu_acesso() não muda: já devolve a congregação de cada cargo.
