-- Depois de criar a SUA conta no site, troque o e-mail abaixo pelo que você usou e rode no SQL Editor.
-- Isso te torna "mestre do jogo": edita qualquer personagem, apaga qualquer mensagem e entra como outra conta.
insert into public.aura_owners (user_id)
select id from auth.users where email = 'TROQUE_PELO_SEU_EMAIL@exemplo.com'
on conflict do nothing;
