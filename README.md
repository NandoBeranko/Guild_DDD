# Guild_DDD

Janela de guild com profissões e receitas para WoW Forever.

- Chat da guild, com a mensagem do dia embaixo e a lista de membros do lado, com os cargos.
- Profissões de todo mundo, e as receitas que cada um sabe ou não sabe (para quem usa o addon).
- Busca de quem faz cada receita, com os materiais.
- Onde conseguir cada receita que falta: vendedor, treinador, missão ou drop, com o lugar no mapa.
- Resumo das lutas de raid por função, em português e inglês, com o link do vídeo.
- Lista de compras, com checagem de preços e compra na casa de leilões.

Os textos seguem o idioma do jogo: português ou inglês.

## Instalar

No WowUp: **Obtenha Addons > Instalar pela URL**, com o endereço deste repositório. Ou baixe o zip em [Releases](https://github.com/NandoBeranko/Guild_DDD/releases/latest) e extraia em `_forever_\Interface\AddOns`.

Abra com o atalho da guild ou com `/ddd`.

## Publicar uma versão

Mude a versão em `Guild_DDD/Guild_DDD.toc` e em `Guild_DDD/Core.lua`, escreva a seção dela no `CHANGELOG.md` e envie para a `main`. A release sai sozinha, no GitHub e no CurseForge.

O WowUp mostra o nome do arquivo como versão, então a release leva também o zip com só o número no nome e um `release.json` que aponta para ele.

## Testes

`lua5.1 tests/test.lua "$PWD/Guild_DDD" "$PWD/tests" /tmp`

## Créditos

Os resumos dos bosses são texto próprio, comparando guias públicos: WoWF Guides, Method, Warcraft Tavern, ConquestCapped, MMONerds e LepreStore. Os vídeos são do [WoWF Guides](https://wowfguides.com/), só com link.

Lista de receitas do LibProfessionDB, de Pimptasty (licença MIT, em `Guild_DDD/LibProfessionDB-LICENSE.txt`). Títulos das receitas do Toolbox (licença MIT, em `Guild_DDD/Toolbox-LICENSE.txt`).

Origem das receitas do [AllTheThings](https://github.com/ATTWoWAddon/AllTheThings) (licença MIT, em `Guild_DDD/AllTheThings-LICENSE.txt`), tirada com `tools/gerar_origens.py`, que usa o leitor do [forever-tradeskilling](https://github.com/9larsons/forever-tradeskilling) (MIT).
