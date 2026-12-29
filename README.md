# GuildFolk

Janela de guild com profissões e receitas para WoW Forever.

- Chat da guild, com a mensagem do dia embaixo e a lista de membros do lado, com os cargos.
- Profissões de todo mundo, e as receitas que cada um sabe ou não sabe (para quem usa o addon).
- Busca de quem faz cada receita, com os materiais.
- Onde conseguir cada receita que falta: vendedor, treinador, missão ou drop, com o lugar no mapa.
- Resumo das lutas de raid por função, em português e inglês, com o link do vídeo.
- Lista de compras, com checagem de preços e compra na casa de leilões.

Os textos seguem o idioma do jogo: português ou inglês.

## Instalar

No WowUp: **Obtenha Addons > Instalar pela URL**, com o endereço deste repositório. Ou baixe o zip em [Releases](https://github.com/NandoBeranko/GuildFolk/releases/latest) e extraia em `_forever_\Interface\AddOns`.

Abra com o atalho da guild ou com `/gfolk`. O antigo `/ddd` também funciona.

## Nome antigo

O addon se chamava Guild_DDD. O zip leva também uma pasta `Guild_DDD`, sem código nenhum, só para o jogo carregar os dados salvos com o nome antigo e o GuildFolk trazê-los. O canal de troca entre os addons também mantém o nome antigo, para quem ainda não atualizou.

## Publicar uma versão

Mude a versão em `GuildFolk/GuildFolk.toc` e em `GuildFolk/Core.lua`, escreva a seção dela no `CHANGELOG.md` e envie para a `main`. A release sai sozinha, no GitHub e no CurseForge.

O WowUp mostra o nome do arquivo como versão, então a release leva também o zip com só o número no nome e um `release.json` que aponta para ele.

## Testes

`lua5.1 tests/test.lua "$PWD/GuildFolk" "$PWD/tests" /tmp`

## Créditos

Os resumos dos bosses são texto próprio, comparando guias públicos: WoWF Guides, Method, Warcraft Tavern, ConquestCapped, MMONerds e LepreStore. Os vídeos são do [WoWF Guides](https://wowfguides.com/), só com link.

Lista de receitas do LibProfessionDB, de Pimptasty (licença MIT, em `GuildFolk/LibProfessionDB-LICENSE.txt`). Títulos das receitas do Toolbox (licença MIT, em `GuildFolk/Toolbox-LICENSE.txt`).

Origem das receitas do [AllTheThings](https://github.com/ATTWoWAddon/AllTheThings) (licença MIT, em `GuildFolk/AllTheThings-LICENSE.txt`), tirada com `tools/gerar_origens.py`, que usa o leitor do [forever-tradeskilling](https://github.com/9larsons/forever-tradeskilling) (MIT).
