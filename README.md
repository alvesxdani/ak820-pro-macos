# AK820 Pro para macOS

Configurador nativo, em Swift, para o teclado Ajazz AK820 Pro ANSI (USB `0C45:800A`).
Feito do zero a partir da análise do driver oficial para Windows. Não é um produto da AJAZZ.

## O que faz

- efeitos de luz, cor por tecla e desligar as luzes;
- imagem ou GIF na tela;
- relógio, suspensão e tempo de resposta das teclas.

Funciona só pelo cabo USB. Remapeamento de teclas, macros e luz no ritmo da música ainda
não existem. Atualização de firmware não será implementada.

## Usar

Requer macOS 26 ou mais novo e o Xcode.

```sh
./scripts/build-app.sh --install   # monta e copia para /Applications
swift run AK820App                 # abre direto, durante o desenvolvimento
swift run ak820                    # linha de comando
swift test                         # não precisa do teclado
```

O app só grava no teclado quando você clica em Aplicar, Enviar ou Acertar relógio.

O app existe em inglês e em português do Brasil. Ele usa o primeiro desses dois que aparecer na lista
de idiomas do macOS, ou inglês se nenhum aparecer. Para trocar só nele, use Ajustes do Sistema > Geral > Idioma e Região > Aplicativos. A linha de comando e o app aberto com
`swift run` ficam em português.

## Compartilhar

```sh
./scripts/build-app.sh --dmg       # cria dist/AK820-Pro-<versão>.dmg
```

O DMG serve para Macs com Apple Silicon ou Intel e não inclui a animação da AJAZZ. Como o app não é
notarizado pela Apple, na primeira vez o macOS bloqueia a abertura; o arquivo
`Como abrir - How to open.txt`, que vai dentro do DMG, explica como liberar. Quem recebe não precisa do Xcode.

## Código

- `Sources/AK820Kit`: protocolo e comunicação USB
- `Sources/AK820App`: interface em SwiftUI
- `Sources/ak820`: linha de comando
- `Packaging/*.lproj`: textos em inglês e português; a chave é o texto em português do código
- `docs/PROTOCOLO.md`: formato dos pacotes e de onde veio cada informação

`Sources/AK820App/Resources/oficial.gif` pertence à AJAZZ; remova antes de publicar o projeto.
