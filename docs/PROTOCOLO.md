# Protocolo do AK820 Pro ANSI (USB `0C45:800A`)

Vale para a placa com controle em `0xFF13`. Outras revisões usam outro protocolo.

| Canal | Usage page | Reports |
|---|---|---|
| Controle | `0xFF13` | feature de 64 bytes, report ID 0 |
| Tela | `0xFF68` | output de 4096 bytes, input de 64 |

**Regra do projeto:** nenhum comando de firmware ou bootloader é implementado.

## Troca de pacotes

Cada envio espera 35 ms antes (`cmd_delaytime` do driver) e é seguido de uma leitura.
Comandos têm a forma `04 <comando>`, com um valor no byte 8. A resposta repete o
comando e traz `01` no byte 3 quando aceito. Pacotes de dados não têm status.

## Efeito de luz

1. `04 18` (START)
2. `04 13`, byte 8 = 1
3. Dados: `[0]` efeito, `[1..3]` RGB, `[8]` arco-íris, `[9]` brilho 0–5,
   `[10]` velocidade 0–5, `[11]` direção, `[14..15]` = `AA 55`
4. `04 02` (COMMIT)
5. `04 F0` (FINISH)

Origem: `DeviceDriver.exe` V1.0.0.5, função em `0x42B16F`. Os projetos citados abaixo
usam valor 1 em START/FINISH e `55 AA` no delimitador; aqui seguimos o driver oficial.
Segundo o ak820pro-modder, cada gravação de luz fica salva na flash.

## Cor por tecla

Duas sessões completas (START … COMMIT, FINISH):

1. `04 13` com byte 8 = 1 e dados: `[0]` = `80`, `[9]` brilho, `[14..15]` = `AA 55`.
2. `04 23` com byte 8 = 9 e nove pacotes crus de 64 bytes. Juntos formam um banco de
   576 bytes com `[led, R, G, B]` na posição led × 4 e `AA 55` no final.

Os índices de LED estão em `KeyLayout.swift`, extraídos do layout ANSI oficial.
Origem: funções em `0x44B900` e `0x44BA10`.

## Ler as cores atuais

1. `04 F5` com byte 8 = 9; a resposta traz `01` no byte 3.
2. Nove leituras de 64 bytes, com 3 ms antes de cada uma. Formam o mesmo banco
   `[led, R, G, B]` da gravação, com a cor que cada LED mostra naquele instante.
3. `04 02`.

Testado em hardware com as luzes apagadas (144 índices em ordem, cor zero) e acesas, pelo app.
O driver repete essa leitura enquanto está aberto. Origem: funções em `0x42AEE0` e
`0x44F3A0`. Não encontramos comando para ler o nome do efeito, a suspensão ou o tempo de resposta.

## Bateria

Envia `20 01`; o valor vem no byte 3. Pelo cabo, este teclado respondeu `FF`,
que não é uma porcentagem. O driver oficial mostra qualquer valor acima de 100 como 100.

## Ajustes

`04 18`, `04 17` com byte 2 = 1 e byte 8 = 1, dados, `04 02`. O driver não manda FINISH.

Dados: `[1]` = 1, `[2..4]` bloqueios de Win, Alt+F4 e Alt+Tab, `[5]` `fn_switch`
(sem efeito em F11/F12 no teste em hardware; o app manda 0),
`[6]` suspensão (0 nunca, 1 = 1 min, 2 = 5 min, 3 = 30 min), `[8]` tempo de resposta 1–5,
`[62..63]` = `AA 55`. O bloco grava tudo de uma vez.

Padrões que o driver põe no banco dele: suspensão 2, resposta 2, o resto 0.
Origem: função em `0x414060` e criação do banco a partir de `0x401CA9`.

## Relógio

`04 18`, `04 28` com byte 8 = 1, dados, `04 02`. Também sem FINISH.

Dados: `00 01 5A`, ano − 2000, mês, dia, hora, minuto, segundo, `00`, dia da semana
(domingo = 0), e `AA 55` em `[62..63]`. Os projetos de referência mandam `04` fixo no
dia da semana; no driver o valor vem de `wDayOfWeek`. Origem: função em `0x423940`.

## Imagem e GIF

`04 18`; `04 72` com byte 2 = posição (1, a única do layout oficial) e a quantidade de
blocos em little-endian nos bytes 8–9; os blocos; `04 02`. Sem FINISH.

Cada bloco de 4096 bytes vai pelo canal `0xFF68` e espera um report de 64 bytes como
confirmação. Os blocos formam uma sequência única, completada com `FF`:

- 256 bytes de cabeçalho: `[0]` quantidade de quadros, `[1...]` tempo de cada um em
  passos de 2 ms, o resto `FF`;
- os quadros de 128×128 em RGB565 little-endian (32768 bytes cada).

Máximo de 140 quadros, com 30 a 500 ms cada, segundo o layout e os textos do driver.
Origem: função em `0x422980`.

## Referências

- https://github.com/wsclx/ak820pro-modder (MIT)
- https://github.com/gohv/EPOMAKER-Ajazz-AK820-Pro
