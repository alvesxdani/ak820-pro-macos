# AK820 Pro para macOS

**Português** | [English](README.en.md)

Configurador nativo para o teclado Ajazz AK820 Pro ANSI, feito em Swift. Ajusta luzes, tela e relógio direto no Mac, sem precisar do Windows.

![Página Cor por tecla, com cada tecla pintada de uma cor](docs/images/per-key-color.pt-BR.png)

## Recursos

- **Efeitos de luz:** 19 efeitos, com cor, brilho, velocidade e direção.
- **Cor por tecla:** pinte cada tecla no desenho do teclado.
- **Tela:** envie uma imagem ou um GIF, com corte e zoom.
- **Ajustes:** relógio, suspensão e tempo de resposta das teclas.

O app está em português do Brasil e em inglês, e só grava no teclado quando você clica em Aplicar, Enviar ou Acertar relógio.

## Requisitos

- Teclado Ajazz AK820 Pro **ANSI** (USB `0C45:800A`), ligado pelo cabo USB e com a chave no modo com fio
- macOS 26 ou mais novo, em Mac com Apple Silicon ou Intel

## Instalação

1. Baixe o DMG na [página de releases](https://github.com/alvesxdani/ak820-pro-macos/releases) e arraste o AK820 Pro para a pasta Applications.
2. Abra o app. O macOS vai bloqueá-lo, porque ele não é notarizado pela Apple. Feche o aviso sem mover o app para o Lixo.
3. Em **Ajustes do Sistema > Privacidade e Segurança**, clique em **Abrir Mesmo Assim**.

## Limitações

- Não funciona por Bluetooth nem pelo receptor sem fio.
- Enviar uma imagem ou um GIF substitui a animação atual, que o app não consegue copiar antes.
- Remapeamento de teclas, macros e luz no ritmo da música ainda não existem.
- O app não atualiza o firmware do teclado, e isso não será implementado.

## Desenvolvimento

Requer o Xcode com Swift 6.2 ou mais novo.

```sh
swift run AK820App                  # abre o app, em português
swift run ak820                     # mostra os comandos da linha de comando
swift test                          # roda os testes, sem precisar do teclado
./scripts/build-app.sh --install    # monta o app e copia para /Applications
./scripts/build-app.sh --dmg        # cria o DMG em dist/
```

| Caminho                                  | Conteúdo                                           |
| ---------------------------------------- | -------------------------------------------------- |
| `Sources/AK820Kit`                       | Protocolo e comunicação USB                        |
| `Sources/AK820App`                       | Interface em SwiftUI                               |
| `Sources/ak820`                          | Linha de comando                                   |
| `Packaging`                              | Ícone, `Info.plist` e textos em inglês e português |
| [`docs/PROTOCOLO.md`](docs/PROTOCOLO.md) | Formato dos pacotes e a origem de cada informação  |

## Créditos

O protocolo foi documentado a partir da análise do driver oficial para Windows, com apoio dos projetos [ak820pro-modder](https://github.com/wsclx/ak820pro-modder) e [EPOMAKER-Ajazz-AK820-Pro](https://github.com/gohv/EPOMAKER-Ajazz-AK820-Pro).
