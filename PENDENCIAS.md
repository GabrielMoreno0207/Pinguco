# Pendências

## Voltar o layout anterior
O layout do salão do boteco foi refeito: mesa de sinuca no centro, dardos na parede da
esquerda, troféus, encosto, barris etc. O rooftop ganhou a mesa de pôquer, e por isso a
mesa alta do meio, a luminária dela e o ventilador mudaram de lugar.
O layout anterior está no commit `5c85cc7`. Para ver como era:

    git show 5c85cc7:scenes/bars/boteco.tscn
    git show 5c85cc7:scenes/bars/rooftop.tscn

Ao voltar, conferir também `scripts/minigames/minigame_spot.gd` (a posição do alvo de dardos
do boteco e o `_rack_balls`) e `scripts/world/seasonal_decor.gd` (os marcadores
MarcaPinheiro e MarcaGuirlanda).

## Melhorar o pôquer
`scripts/minigames/poker_game.gd`, mesa em `Salao/Poquer` no rooftop. Ideias:
- As cadeiras pretas somem no piso escuro: dar outra cor ao estofado.
- Animar melhor a entrega e a troca das cartas, e dar som de fichas.
- Mostrar a aposta e o prêmio com fichas indo e vindo na mesa.
- Pensar num modo contra fregueses (blefe), além do pôquer contra a banca.
