# convidar-pessoa

Convida alguém por e-mail e cria perfil, vínculo e cargos. **Só o presbítero** pode usar,
e não serve para criar outro presbítero.
Os `cargo_ids` têm de ser cargos ativos da congregação do convite.

Publicar: `supabase functions deploy convidar-pessoa` (depois do `supabase db push`).
As chaves `SUPABASE_URL`, `SUPABASE_ANON_KEY` e `SUPABASE_SERVICE_ROLE_KEY` já existem no
ambiente da função; não colocar nenhuma no código nem no site.

No painel, em Authentication > URL Configuration, apontar o endereço do site (é para lá
que o link do convite leva).

Chamada pelo site (usuário logado):

```js
supabase.functions.invoke('convidar-pessoa', {
  body: { email, nome, congregacao_id, papel, cargo_ids }
})
```

Respostas: 201 `{id}`; 400 dados inválidos; 401 sem login; 403 sem permissão ou origem;
409 e-mail já cadastrado; 500 falha (sem detalhes; ver os logs da função).
