-- =====================================================================
-- Quem deixa de ser secretário não tem mais acesso às atas (regra do dono).
-- O autor só lê, edita, anexa e remove anexos enquanto tiver o vínculo de
-- secretário na congregação da ata (e o perfil ativo). O presbítero continua
-- com acesso total (em aal2). Secretário segue sem exigência de 2 etapas.
-- =====================================================================

-- Usada por ata_arquivos e, via acessa_pasta_ata, pelo bucket "atas".
-- "create or replace" preserva os privilégios já definidos.
create or replace function privado.acessa_ata(ata uuid, escrever boolean) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.atas a
    where a.id = ata and privado.presbitero_ou_autor(a.registrada_por)
      and (privado.e_presbitero()
           or privado.tem_papel(a.congregacao_id, array['secretario']::public.papel[]))
      and not (escrever and a.aprovada));
$$;

-- As políticas da própria tabela olham as colunas da linha (e não acessa_ata),
-- para que "insert ... returning" enxergue a ata recém-criada.
alter policy ver on public.atas
  using (privado.presbitero_ou_autor(registrada_por)
         and (privado.e_presbitero()
              or privado.tem_papel(congregacao_id, array['secretario']::public.papel[])));
alter policy alterar on public.atas
  using (privado.presbitero_ou_autor(registrada_por)
         and (privado.e_presbitero()
              or privado.tem_papel(congregacao_id, array['secretario']::public.papel[])))
  with check (privado.presbitero_ou_autor(registrada_por)
         and (privado.e_presbitero()
              or privado.tem_papel(congregacao_id, array['secretario']::public.papel[])));

comment on table public.atas is
  'Atas de reunião. Só o presbítero e o autor (enquanto secretário da congregação) acessam; depois de aprovada, fica travada.';
