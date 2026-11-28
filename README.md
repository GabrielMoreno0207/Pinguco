# Pinguço

Comédia em primeira pessoa: você é dono do **Bar do Pinguço** e precisa servir os fregueses
até eles capotarem no balcão. Quanto mais bêbado o freguês, mais enrolado fica o pedido, e
você precisa decifrar o que ele quer pela cor, pela letra, pelo símbolo e pelo contexto.

Protótipo jogável feito em **Godot 4.7 (GDScript)**. O cenário de cada ponto é uma **cena do
Godot** (`scenes/bars/boteco.tscn`, `praia.tscn`, `rooftop.tscn`): abra no editor para ver o
bar montado e mexer nas peças. A `scenes/main.tscn` já traz o boteco dentro. Tudo que aparece
no cenário (sala, balcões, móveis, decoração, bebidas com rótulo, o mundo lá fora) é modelo
feito no **Blender** por script (`tools/blender/model_*.py`), exportado para `assets/models/`
(os `.blend` de cada peça ficam em `art/blender/`). Pisos, paredes, mar, rua, prédios, TV e
céu são shaders (`assets/shaders/`, com os materiais prontos em `assets/materials/`). Sons e
música sintetizados continuam gerados em código. As malhas dos fregueses e das mãos do jogador são esculpidas por
código fora do jogo (`tools/bake_customers.py` e `tools/bake_hands.py`) e ficam gravadas em
`assets/customers/` e `assets/hands/`. As fontes são duas fontes livres (OFL).

## Como rodar

1. Instale o [Godot 4.7](https://godotengine.org/download) (versão padrão, não a .NET).
   O executável fica fora do controle de versão; aponte `godot` para onde você o salvou.
2. Num clone novo, importe uma vez. A pasta `.godot/` não é versionada, e sem ela o Godot
   não conhece as classes do projeto: o jogo abre numa tela preta.

```bash
godot --headless --path . --import
```

3. Abra `project.godot` no editor e aperte **F5**, ou rode pela linha de comando:

```bash
godot --path .
```

### Controles

| Teclado e mouse | Controle | Ação |
|---|---|---|
| WASD | analógico esquerdo | andar |
| Mouse | analógico direito | olhar |
| E / clique | A / RB | interagir (**segure** para servir/preparar) |
| Q | X | descartar o que está na mão |
| Shift | LB / L3 | correr |
| Esc / P | START | pausar |

As teclas podem ser trocadas em **Opções → CONTROLES** (gravadas em `user://settings.cfg`,
seção `[keys]`). Os avisos na tela ("[E] Pegar copo") mostram a tecla atual, ou o botão do
controle quando ele é o último usado. Volantes, pedais e manches que o Windows apresenta
como "joypad" são ignorados (o `Controls` só aceita gamepads).

### Como jogar

1. Pegue um **copo** (bandeja "COPOS" na bancada de trás) e apoie numa das 3 áreas de
   **PREPARO** do balcão.
2. Pegue a **garrafa** certa (geladeira, prateleira ou jarras da bancada), mire no copo e
   **segure E** até a barra encher. A garrafa volta sozinha para o lugar.
3. Pegue o copo pronto e entregue (E) ao **freguês certo**.
4. Cada dose aumenta a embriaguez **daquele** freguês. Ao chegar no limite, ele capota, dorme
   e depois vai embora, liberando a banqueta.
5. Sobre a cabeça de cada freguês fica um **bafômetro** (4 faixas, de Sóbrio a Chumbado) e um
   ícone de **fome**. Cada bebida alcoólica dá fome. Quando a coxinha do ícone fica laranja
   com "!", ele já está alegre e pode pedir um **salgado** da estufa (coxinha ou pastel).
   Atender **corta o porre**, e o bafômetro pisca em azul. Deixar estourar a paciência conta
   como vacilo. Água e refrigerante também "rebatem".

O cardápio de giz na parede atrás do balcão mostra cor, letra, símbolo e preço de cada bebida.

### Abertura, menu e opções

O jogo abre com a tela de abertura (aperte qualquer tecla). Depois vem o menu principal, com
a câmera passeando pelo bar atual ao fundo:

- **ABRIR O BAR / CONTINUAR · DIA N**: começa o turno.
- **BAR FECHADO**: entra sem abrir o turno, para recolher o caixa, investir e arrumar.
- **COMO JOGAR**, **OPÇÕES**, **NOVO JOGO** (apaga o progresso, com confirmação)
  e **SAIR**.

As **Opções** têm duas abas, salvas em `user://settings.cfg`:

- **GERAL**: volumes, tela cheia, qualidade gráfica (BAIXA / MÉDIA / ALTA), renderizador
  (PADRÃO = Forward+, ou COMPATÍVEL = OpenGL; vale ao reabrir o jogo) e **idioma**
  (automático, português ou inglês).
- **CONTROLES**: sensibilidade do mouse e do controle, campo de visão, balanço da câmera,
  inverter o eixo vertical e troca de teclas (com RESTAURAR PADRÃO).

Na pausa (Esc) também há Opções e Menu principal. Durante o primeiro turno aparece ainda
**PULAR TUTORIAL**.

### Primeiro turno guiado

Num jogo novo, o primeiro turno é um tutorial: o relógio fica parado, a paciência
congelada e só entra um freguês (um tiozão que pede cerveja). Um cartão à esquerda diz o
passo, e uma seta amarela quica em cima do que usar: andar e olhar, pegar o copo, apoiar no
preparo, pegar a garrafa, segurar para servir, devolver a garrafa, pegar o copo pronto e
entregar. Depois vêm três dicas (bafômetro, pistas e fome) e o turno normal começa. Fica
salvo em `BarProgress.tutorial_done`. Saves de antes do tutorial já contam como feitos.

### Idiomas

O texto-fonte é o português: cada frase é a chave da tradução, e o inglês fica em
`i18n/en.po` (registrado em `project.godot`). Labels com texto fixo se traduzem sozinhos.
Texto montado no código passa por `tr()` / `Loc.t()` **antes** do `%`. Nomes de bebidas
genéricas são traduzidos (Beer, Wine, Soda...). Os brasileiros ficam (Pinga, Caipirinha,
Quentão, Coxinha...), assim como os apelidos dos fregueses, os nomes dos bares e as letras
das garrafas. Para achar texto ainda sem tradução: `python tools/i18n/check_po.py`.
Para testar em inglês sem mexer nas opções: `godot --path . -- --lang=en`.

### Fora do expediente: caixa, investimentos e arrumação

No fim do turno a féria vai para a **gaveta da caixa registradora** (bancada de trás, perto
da geladeira). Em **FECHAR O CAIXA** a freguesia vai embora e você anda livre pelo bar fechado.
Também dá para entrar direto pelo menu, em **ARRUMAR O BAR**.

- **Caixa registradora**: o primeiro E recolhe o dinheiro da gaveta para o saldo. Depois, o E
  abre o **caderninho do bar**, que tem três abas:
  - **Atendimento**: banqueta extra (+2 lugares), cardápio reajustado (preços +15%),
    equipamento novo (preparo 15% mais rápido), amendoim de cortesia (paciência +15%) e
    letreiro de neon (placa ABERTO na fachada; fregueses chegam 12% mais rápido).
  - **Reformas**: mudam o visual do bar, e cada nível rende +R$ 1 de gorjeta por pedido.
    Pintura nova (some a parede descascada), piso novo, iluminação (varal de lâmpadas, depois
    neon nas paredes), TV de tela grande (troca a TV de tubo e põe uma segunda TV), decoração
    (plantas e quadros, depois a jukebox, que passa a tocar phonk no lugar do rádio) e mobília nova (banquetas estofadas, toalha e vela
    nas mesas).
  - **Mudar de ponto**: depois de um tempo o Pinguço pode abrir um bar totalmente novo
    (veja abaixo).

  Tudo vale a partir do próximo turno.
- **Arrumar as bebidas**: pegue qualquer garrafa e aponte para um **círculo amarelo** (lugar
  vazio na geladeira, na prateleira ou na bancada) ou para outra garrafa, para trocar as duas
  de lugar. A arrumação vale para os turnos seguintes.
- **Esc → ABRIR O BAR** começa o próximo dia.

### Mudar de ponto

| Ponto | Onde | Requisitos | Preço | Economia |
|---|---|---|---|---|
| Bar do Pinguço | Vila Esperança | início | | preços x1.0, 4 banquetas |
| Pinguço Beach Club | Orla da praia | dia 5 e 3 reformas | R$ 1.200 | preços x1.5, 5 banquetas, mais movimento |
| Pinguço Rooftop | Cobertura no Centro | dia 10 e 4 reformas | R$ 3.200 | preços x2.2, 5 banquetas, muito movimento |

Cada ponto é um bar novo, com formato próprio e um mundo de verdade lá fora:

- **Bar do Pinguço**: boteco de azulejo com balcão em L, mesas de bar de metal e sinuca. Pelas
  portas se vê a rua (casas, padaria, postes com fiação, carros passando).
- **Beach Club**: quiosque de palha aberto no meio da areia, com mar, salva-vidas, barco e
  guarda-sóis em volta.
- **Rooftop**: terraço com pergolado e guarda-corpo de vidro no alto de um prédio, com DJ,
  sofá e a cidade acesa em volta. Os fregueses chegam pelo elevador.

Cada ponto também tem um **desafio** que roda durante o turno (`BarChallenge`):

| Ponto | Desafio | O que acontece |
|---|---|---|
| Bar do Pinguço | Dia de jogo | Sai gol na TV e todo mundo que estava pensando pede junto. |
| Beach Club | Sol de rachar | Drinque pronto esquenta em 20 s; quente, o freguês devolve (conta como erro). |
| Rooftop | Luz de balada | No drop do DJ a luz colorida pinta a ficha dos pedidos: a cor engana, valem a letra e o símbolo. |

Melhorias, reformas e arrumação começam do zero (e custam mais) no ponto novo. A área atrás
do balcão mantém o mesmo formato, então o jeito de jogar não muda.

Dia, ponto, saldo, gaveta, melhorias e arrumação ficam salvos em `user://bar_progress.json`. O botão
"zerar progresso" do menu apaga tudo. Os modos de teste não leem nem gravam esse arquivo.

## Testes automatizados

```bash
# headless: 118 verificações de ponta a ponta (movimento, raycast, preparo, entrega,
# validação, atraso, embriaguez individual, fome/salgados, capotar, liberar banqueta,
# fim de turno)
godot --headless --path . -- --autotest

# com janela, salvando screenshots em user://shots
godot --path . -- --autotest --shots

# benchmark de FPS (sem vsync, nas três qualidades; --shots salva capturas)
godot --path . -- --bench
godot --path . --rendering-method gl_compatibility -- --bench   # compara com o OpenGL

# vitrine: garrafas, mãos, fichas, os 6 fregueses (de frente, 3/4, perfil, sentados) e as
# expressões neutro/feliz/bravo/bêbado de cada um em user://shots/gallery_*
godot --path . -- --gallery
```

Outras opções: `-- --low` força o modo leve e `-- --high` força o modo completo.

## O que está implementado

- **Cenário**: buteco completo com balcão de madeira e azulejo, 4 banquetas, prateleiras,
  geladeira "GELADA" com porta de vidro, bancada com pia, copos, jarras, liquidificador e
  caixa registradora, estufa de salgados, mesas e cadeiras de plástico, sinuca, engradados,
  TV passando futebol, ventiladores de teto, bandeirinhas, cartazes ("FIADO? SÓ AMANHÃ!"),
  flâmula, calendário, relógio de parede que acompanha o turno, porta de enrolar e a rua lá
  fora. Piso de caquinhos vermelhos e azulejos são shaders procedurais.
- **Jogador**: CharacterBody3D com WASD, mouse, gravidade, colisão, balanço de câmera,
  passos, tremida de câmera e mãos em primeira pessoa esculpidas (malha contínua com
  esqueleto em cada falange, unhas, nós dos dedos, antebraço com pelinhos, manga dobrada e
  relógio). Ao pegar algo, cada dedo fecha até encostar no item (o raio é medido pela malha,
  então a mão abraça uma long neck ou abre numa jarra), o dedão cruza a frente, e o
  antebraço gira para servir. Paredes invisíveis mantêm o jogador atrás do balcão.
- **Interação**: raycast da câmera, destaque pulsante em amarelo no objeto mirado, prompt
  com a ação ("Pegar Cerveja", "Segure: Amassando o limão"), dicas quando a ação não é
  possível e anel de progresso na mira.
- **12 bebidas + 2 salgados** em um banco central (`BeverageDatabase`): Cerveja, Pinga,
  Vinho, Caipirinha, Batida, Refrigerante, Quentão, Whisky, Tequila, Gin Tônica, Jurubeba e
  Água, mais Coxinha e Pastel. Cada item tem nome, cor, letra, símbolo, modelo 3D, tempo de
  preparo, força, preço e gírias. Os 14 símbolos são temáticos: caneca de chope (cerveja),
  barril (pinga), cacho de uva (vinho), meia rodela de limão (caipirinha), morango (batida),
  raio, chama, coroa, sol, lua, folha, gota, coxinha e pastel. Eles usam o mesmo polígono no
  HUD e em 3D e têm estilo de adesivo (miolo claro e contorno escuro, legível em qualquer
  cor de ficha). No HUD ganham detalhes desenhados (espuma, aduelas, gomos, sementes...),
  e a ficha mostra a letra num selinho no canto. Em 3D a borda é exata
  (`Geometry2D.offset_polygon`).
- **Bebidas modeladas no Blender** (`tools/blender/model_drinks.py`): um `.glb` completo por
  bebida, com ombro e gargalo suaves gerados a partir de um perfil. Os modelos incluem:
  - long neck com tampinha;
  - garrafa de cachaça com rolha;
  - garrafa de vinho com cápsula;
  - garrafa quadrada de importado com selo;
  - jarra com alça, gelo e limão;
  - panela de quentão no fogareiro;
  - lata;
  - pratinho de salgado.

  O rótulo é uma faixa de papel com bordas e filetes na cor da bebida e, na frente, uma
  plaquinha emoldurada com o medalhão do símbolo e a letra. A plaquinha é **enrolada** no
  vidro (fatiada e dobrada na curva), então se lê inteira de frente, sem a letra sumir na
  curva. O vidro tem reflexo, e as geladas têm gotas de condensação. As jarras têm
  líquido translúcido, rodelas de limão com gomos ou morangos com folhinha. O copo servido
  mostra a superfície do líquido, e cada bebida tem seu enfeite (colarinho cremoso,
  rodelas de limão e gelo, borda de sal, rodela de pepino, laranja e canela, canudinho...).
- **Pedidos**: balões de fala projetados sobre a cabeça do freguês, com texto, ficha da
  bebida com as pistas visíveis e barra de paciência. A entrega só é válida se for **este**
  freguês, com pedido aberto e a bebida certa. Entregar ao freguês errado conta como erro e
  o copo continua na sua mão.
- **Embriaguez em 4 estágios** (Sóbrio, Alegre, Bêbado e Chumbado), individual por freguês.
  O texto distorcido é gerado **a partir do pedido verdadeiro**, e o id da bebida nunca se
  perde:
  - Alegre: vogais esticadas, letras duplicadas, risadas.
  - Bêbado: gírias ("loira gelada", "marvada"), nome truncado, fala enrolada (s→x),
    trocas de letras e *hic*. A ficha mostra 2 das 3 pistas.
  - Chumbado: frases fragmentadas, palavras omitidas e frases absurdas ("cadê meu
    cavalo?"). A ficha mostra 1 pista, mas sempre sobra um pedaço do nome ou uma gíria.
    "Mais uma daquela!" usa o contexto (última bebida, mostrada no bafômetro).
  - Além do texto: pálpebras caindo, olhos vesgos, bochechas e nariz vermelhos, balanço do
    corpo, soluços, voz mais grave e arrastada, pedidos mais rápidos e imprevisíveis (o
    freguês às vezes muda de ideia ou pede qualquer coisa).
- **6 perfis de freguês** (`CustomerDatabase`), cada um com visual, falas, tolerância,
  sensibilidade, paciência, ritmo, número de vacilos tolerados, gorjeta, ritmo de fome,
  bebidas favoritas e gestos próprios. Os bonecos são **modelados** no estilo bonequinho de
  vinil: malha contínua de plástico liso (sem contorno), cabeça oval, olhões brancos
  saltados com pupila pretinha, sobrancelhas grossas, nariz de bolinha e corpo esguio. O
  corpo é uma malha só, com esqueleto (ombro, cotovelo, quadril, joelho e a barriga do
  Tiozão) que dobra ao sentar, andar e gesticular. As roupas têm barras, golas, bolsos e
  estampas recortadas na malha, e cada tipo tem seu calçado (tênis, sapato, coturno,
  chinelo, scarpin). Cada freguês **sorteia** tom de pele, cor da roupa, variações de
  acessório (boné, touca, mochila) e altura (com semente no apelido).
  - **Expressões** (`CustomerRig.set_expression`): feliz (maçãs do rosto sobem, olhos
    apertados por baixo, boca em "U"), bravo (pálpebras inclinadas, sobrancelhas tortas,
    boca prensada em "∩") e bêbado (olhos desiguais, uma sobrancelha erguida, boca torta e
    meio aberta). O `CustomerController` só repassa o humor que já calculava.
  - **O Tiozão**: regata, careca brilhante, bigodão, caneta na orelha, cordão,
    bermuda e chinelo. Tolerância alta, barrigão que balança na risada.
  - **O Valentão**: braços de academia, tatuagem "MÃE", cicatriz, boné pra trás, brinco,
    corrente e coturno. Impaciente, soca o balcão.
  - **O Falante**: camisa havaiana com gola, botões, bolso e caneta, além de topete e óculos
    com lente. Gesticula sem parar e muda de ideia.
  - **A Fofoqueira**: bobes no cabelão, cílios, pinta, batom, pérolas, saia rodada, bolsa e
    leque. Se abana, põe a mão na boca para fofocar e é fraca para bebida.
  - **O Universitário** (novo): moletom com capuz e cordinhas, mochila, touca, cavanhaque,
    olheiras, fone e celular aceso na mão. Duro, fraco e sempre com fome.
  - **O Malandro** (novo): chapéu panamá, camisa listrada, bigodinho fino, sapato bicolor e
    anel. Batuca samba no balcão, tira o chapéu quando gosta e aguenta muito.
- **Bafômetro sobre a cabeça** (`StatusTag`): sempre visível com o freguês no bar. Mostra
  uma carinha com a cor do estágio, a barra de 4 faixas, o marcador animado e o ícone de
  fome. O painel do freguês mirado mostra também a fome (●●●○○).
- **Fome e salgados**: cada bebida alcoólica soma `hunger_rate` (mais rápido quando
  bêbado). Com fome **e** já alegre, o freguês pode pedir coxinha ou pastel com frases
  próprias ("Mestre, tem coxinha? Não almocei..."). O pedido também é distorcido pela
  bebedeira. O salgado vem pronto da estufa (sem copo): o jogador pega e entrega. Ao comer,
  o freguês zera a fome e a embriaguez **cai**, o que é ruim para o objetivo de fazê-lo
  capotar. Com fome, ele põe a mão na barriga.
- **Capotar**: cabeça cai no balcão com quique, "tum", tremida de câmera, Zs flutuando e
  ronco. Aparece um banner engraçado ("Tio Valdir capotou contando a piada do pavê!"). Depois
  o freguês acorda assustado e sai cambaleando.
- **Turno**: das 18h às 2h (5 min reais). Os fregueses chegam cada vez mais rápido. A
  paciência estoura e gera atraso; vacilos demais e o freguês vai embora bravo e o bar
  perde fama. Com zero estrelas, o turno acaba mais cedo.
- **HUD**: dinheiro, atendidos, capotados, acertos/erros/atrasos, relógio de giz com tempo
  restante, fama (estrelas), item na mão, bafômetro do freguês mirado, textos flutuantes de
  acerto/erro/atraso com combo, telas de início, pausa e resultados (com título de
  ranking).
- **Áudio**: arquitetura de buses (Music, SFX, Voice, Ambience) e registro por nome. Se
  existir `assets/audio/<nome>.ogg|.wav|.mp3`, ele é usado. Já vêm gravados: servir
  (`pour`), caixa registradora (`coin`), sininho da porta (`doorbell`), vidro quebrando
  (`glass_break`), a música do expediente (`music`, "Noite de Barzinho"), que é a
  faixa padrão em qualquer tela, e o phonk (`music_jukebox`), que só toca quando a jukebox está
  instalada — trocadas com crossfade (créditos em `assets/audio/CREDITS.txt`).
  O resto é sintetizado: tilintar de copo, garrafa, acerto, erro, atraso, passos, vozes
  cartunescas em "sílabas" (tom por perfil, arrastadas quando bêbados), risadas, resmungos,
  ronco e burburinho de bar.

## Arquitetura

```
scenes/
  main.tscn                     raiz do jogo, com o boteco em World/Bar (para ver no editor)
  bars/                         boteco.tscn, praia.tscn, rooftop.tscn: o cenário de cada ponto
  bottles/                      uma cena por garrafa (modelo + área de clique + plaquinha)
  interactables/                pia, copos, caixa, preparo, lugar de garrafa, bandejas
scripts/
  main.gd                       põe o bar do ponto atual no mundo e controla menu/turno/pausa
  data/        BeverageData, CustomerProfile (Resources), BarLocations (temas dos pontos)
  systems/     BeverageDatabase*, CustomerDatabase*, GameManager*, AudioManager*,
               BarProgress* (save), Settings* (opções)  (*autoload)
               OrderSystem, DrunkennessSystem, CustomerSpawner, ShiftManager, BarChallenge
  player/      PlayerController, InteractionSystem, Hands
  interaction/ Interactable (base), BottleDispenser, BottleSlot, CashRegister, GlassStack,
               PrepStation, SnackTray, TrashBin, HeldItem
  customers/   CustomerController, CustomerRig, CustomerHitbox, Seat
  ui/          HUDController, MainMenu, OptionsPanel, SpeechBubble, StatusTag, ...
  visual/      Mats e ToonKey (materiais cartum pelo nome), SymbolShapes, BeverageModels
  world/       Bar (aplica o save na cena pronta), Spinner, BarShaders
  tests/       auto_test.gd, bench.gd, gallery.gd
assets/
  models/      bar/ interior/ decor/ props/ drinks/ outside/  (.glb do Blender)
  shaders/     *.gdshader        materials/  *.tres (materiais dos shaders)
tools/
  blender/     common.py + model_interior, model_decor, model_drinks, model_bars,
               model_props, model_outside (rodar dentro do Blender)
  godot/       toon_import.gd (monta o material cartum na importação dos .glb),
               dump_blender_data.gd (grava o catálogo de bebidas para o Blender)
  sdf_sculpt.py, bake_customers.py, bake_hands.py   fregueses e mãos (malhas esculpidas)
```

- **Mexer no cenário**: abra a cena do ponto em `scenes/bars/` e mova, duplique ou apague os
  nós. O que cada reforma compra está no nó `Reformas` (escondido: ligue o olho para ver) e
  as banquetas em `Lugares`. O `Bar` (`scripts/world/bar.gd`) só mostra o que o save já
  comprou, espalha as banquetas, acerta os preços do cardápio e põe as garrafas no lugar.
- **Mexer num modelo**: edite a função dele em `tools/blender/model_*.py` e rode o script no
  Blender; o `.glb` é reimportado e todas as cenas que o usam mudam juntas. Cada peça sai
  com um material cujo nome descreve o visual (`toon_RRGGBB_r80_e000_o1`, `glass_...`,
  `flat_...`, `ext_nome`; ver `scripts/visual/toon_key.gd`). Para outra cor numa instância
  só, ligue *Editable Children* e troque o `material_override` da peça.
- Os sistemas se comunicam por **sinais**. O HUD escuta `GameManager`, `ShiftManager` e
  `InteractionSystem`, e só os balões acompanham a câmera a cada frame.
- **Adicionar uma bebida**: inclua um dicionário em `BeverageDatabase.CATALOG` ou salve um
  `BeverageData` `.tres` em `res://data/beverages/`. Para ela ter modelo com rótulo próprio,
  rode `tools/godot/dump_blender_data.gd` e depois `tools/blender/model_drinks.py` (sem isso
  ela usa o modelo de outra bebida com o mesmo recipiente). O dispenser ocupa sozinho o primeiro
  `BottleSlot` livre da geladeira, da prateleira ou da bancada, conforme `station`. Se o
  jogador já tiver arrumado a garrafa, ela vai para o lugar salvo.
- **Adicionar um freguês**: inclua um perfil em `CustomerDatabase.PROFILES` ou salve um
  `.tres` em `res://data/customers/`. Um tipo de corpo novo também precisa de uma função de
  modelo em `tools/bake_customers.py` e de uma entrada em `CustomerRig.FILES`.
- **Mexer no visual dos fregueses**: edite `tools/bake_customers.py` e rode
  `python tools/bake_customers.py` (precisa de `numpy`, `scikit-image` e
  `fast-simplification`; `--fast` gera uma prévia com voxel maior). Cada freguês é a união
  suave de primitivas num campo de distância: o script extrai a malha, simplifica, recorta
  as bordas de cor (roupa, cabelo, listras, bolinhas) e calcula os pesos do esqueleto. A
  escultura é feita em pose A (braços e pernas afastados) para nada se fundir com o
  tronco. Confira com `godot --path . -- --gallery` (as capturas `gallery_body_*` mostram
  a roupa de perto, de frente e de costas). Detalhe de roupa bom é **forma e faixa de
  cor**: viés nas cavas, faixa na cintura, passantes, lapela de bolso. Linha pintada fina
  (pesponto) e vinco muito raso ficam menores que o voxel do corpo e viram "arranhões".
- **Exportar o jogo**: os `.bin` não são recursos do Godot. No preset de exportação, inclua
  `assets/customers/*.bin` em *Filtros para exportar arquivos/pastas não-recurso*.
- **Mexer no ícone**: edite `tools/make_icon.py` e rode `python tools/make_icon.py` (precisa de
  `pillow`; `--preview` salva um PNG grande para conferir). Ele gera `assets/icon.png`, usado
  como ícone da janela, e `assets/icon.ico`, para apontar em *Application > Icon* ao exportar
  no Windows.

## Decisões importantes

- **Godot 4 + GDScript**, como pede o prompt para projeto vazio. As skills do repositório
  [gamedev-agent-skills](https://github.com/minhhoit/gamedev-agent-skills) usadas como guia
  foram router, godot-gdscript, godot-nodes-scenes, godot-signals-groups,
  godot-3d-essentials, godot-physics, godot-ui-control, godot-animation, godot-resources,
  godot-audio, camera-systems, game-feel, game-ui-ux, audio-design, create-game-assets e
  prototype-fast.
- **Cenário em cenas, modelos no Blender**. O bar de cada ponto é um `.tscn` montado com
  instâncias dos `.glb`, para dar para ver e editar tudo no editor. Fregueses, mãos e a
  interface continuam montados por código.
- **Arte**: o cenário usa estilo toon com contorno por casca invertida e cores saturadas.
  Os fregueses usam plástico liso, como bonequinhos de vinil, com malhas esculpidas por
  SDF em vez de primitivas encaixadas. As animações são procedurais (tweens e senoides)
  em vez de AnimationPlayer, o que facilita reagir à embriaguez em tempo real. O
  controlador gira nós comuns, e o `CustomerRig` copia esses nós para o esqueleto a cada
  frame.
- **Fluxo de preparo** com 3 etapas (copo → servir segurando E → entregar). Isso dá o
  "trabalho de bar" sem virar menu. A garrafa volta sozinha para evitar tédio.
- **Refrigerante e água "rebatem"**: têm força negativa e baixam um pouco a embriaguez. É um
  detalhe de humor e de estratégia.
- **Salgados reaproveitam `BeverageData`** (`category = FOOD`, força negativa). Pedido,
  validação, pistas, ficha e distorção funcionam iguais, sem código duplicado.
  `BeverageDatabase.drinks()` e `foods()` separam os dois onde importa (garrafas,
  preferências). O salgado é um **dilema**: atender corta o porre, recusar gera vacilo e
  pode fazer o freguês ir embora bravo.
- **Com 12 cores, a cor sozinha fica ambígua**. Por isso, quando um pedido "Chumbado" mostra
  só 1 pista, ela é sempre letra ou símbolo, nunca só a cor.
- **Forward+ por padrão, OpenGL de reserva**. O jogo usa o Forward+ (Vulkan/D3D12): luzes
  pontuais, sombras, glow, fog e oclusão de ambiente. Na ALTA, o antisserrilhado é MSAA 4x +
  SMAA (no lugar do supersampling 1,5x); na BAIXA, o 3D é desenhado a 77% com FSR. Numa
  RTX 3060 a 1600x900, a ALTA fica em ~3,8 ms de GPU (~215–270 FPS). Se a placa não tem
  Vulkan nem D3D12, o Godot cai sozinho para o OpenGL
  (`rendering_device/fallback_to_opengl3`). Também dá para forçar nas Opções
  (renderizador COMPATÍVEL), o que grava `user://render.cfg` (lido pelo
  `application/config/project_settings_override`).
- **Modo leve no OpenGL (placas antigas)**. No renderer de compatibilidade, o jogo ativa um
  **modo leve** automaticamente:
  - uma luz direcional no lugar das 9 luzes pontuais;
  - Environment mínimo (sem glow, fog ou ajustes, que custavam metade do frame);
  - 3D a 60% da resolução, com o HUD nítido;
  - shading por vértice e piso pré-renderizado em textura.

  Além disso, ao carregar a cena toda a geometria parada é **mesclada por material** e a
  tesselação se adapta ao tamanho. Resultado: de 3 para ~28 FPS numa GeForce 210.
- **Shaders sem `fract(sin())`**. O hash clássico com seno perde precisão em placas NVIDIA no
  Vulkan, e as manchas da parede viravam blocos retangulares. Os shaders do cenário usam
  um hash só com `fract` e multiplicações, que dá o mesmo resultado em qualquer placa.
- **Fregueses com navegação**. Ao montar o bar, uma malha de navegação é feita na hora a
  partir das colisões (paredes, balcão e mesas, camadas 1 e 16). O caminho da porta até a
  banqueta contorna as mesas. No salão, cada freguês desvia de quem está perto (afasta de
  lado, contorna pela direita quem está na frente, e quem vem atrás diminui o passo, com
  desempate fixo para os dois nunca pararem juntos). Antes era o RVO do
  `NavigationAgent3D`, que travava a fila na porta. Do ponto de parada até a banqueta o
  passo continua direto. O autotest solta todos os fregueses de uma vez e confere que
  ninguém para mais de 0,75 s nem passa por dentro do outro.

## Limitações conhecidas

- Os sons são sintetizados (placeholders) e as vozes são "blablablá", sem dublagem.
- No OpenGL de uma GeForce 210 o jogo roda a ~24–28 FPS.
- O controle usa nomes de botão do Xbox (A, X, LB...); ainda não há ícones de PlayStation.
- A troca de teclas cobre teclado e mouse; os botões do controle são fixos.

## Próximas melhorias prioritárias

1. Animação de sentar/levantar mais rica.
2. Ícones de botão por controle (Xbox/PlayStation) e troca dos botões do controle.
3. Áudio real (vozes gravadas, foley) no lugar dos placeholders. A arquitetura já carrega
   por nome.
4. Progressão: mais pontos (com layout de balcão diferente), novos fregueses (o Bebum Filósofo, o
   Turista), bebidas misturadas (receitas com 2 garrafas) e salgados que precisam ser
   fritos.
5. Eventos de caos: jogo na TV (todo mundo pede ao mesmo tempo), queda de energia, fiscal.
6. Visual: texturas pintadas à mão, partículas (espuma, respingos) e luz baked para GPUs
   fracas.

## Créditos

- Fontes: [Lilita One](https://fonts.google.com/specimen/Lilita+One) e
  [Fredoka](https://fonts.google.com/specimen/Fredoka), ambas sob a SIL Open Font License
  (licenças em `assets/fonts/`).
- Todo o resto (modelos feitos no Blender por script, shaders, sons e música) foi criado
  para este projeto.

## Garrafas do expediente (roguelike)

Três vezes por expediente o jogo para e aparecem três garrafas na tela, cada uma com um
efeito escrito, que vale até o bar fechar. Tem garrafa da sorte e do azar, e uma tem que ser
levada. Com 5% de chance uma delas é o **absinto**: o balcão inteiro pede absinto, uma dose
leva qualquer freguês a 100% de embriaguez e cada capotado rende um extra.

- Regras e lista de efeitos: `scripts/systems/shift_perks.gd` (para criar um efeito, acrescente uma linha em `PERKS`).
- Tela de escolha e animação: `scripts/ui/perk_screen.gd`, `absinto_fx.gd`, `neon_rays.gd`.
- Modelos (Blender, `tools/blender/model_drinks.py`): `perk_sorte.glb`, `perk_azar.glb`, `absinto.glb`.
- Para testar: `godot --path . -- --perks` (garrafas logo no começo) ou `-- --absinto` (o absinto sempre vem).

## Texturas do cenário de fora

Casas, carros, calçada, árvores e areia usam texturas desenhadas por shader
(`assets/shaders/textura.gdshader`): reboco, telha, madeira, portão, lataria, calçada,
folhagem, casca e areia. A peça escolhe a textura e a cor pelo nome do material
(`tex_reboco_RRGGBB_o1`, ver `scripts/visual/toon_key.gd`); no Blender é `TX("reboco", cor)`.
Depois de trocar uma peça de `T(...)` para `TX(...)` e reexportar, rode
`godot --headless --path . res://tools/godot/retexture_scenes.tscn` para as cores trocadas
por instância nas cenas dos bares ganharem a mesma textura.
