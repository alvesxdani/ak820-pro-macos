import AK820Kit
import Foundation

let usage = """
Uso:
  ak820 info                      detecta o teclado, sem enviar nada
  ak820 bateria                   consulta a bateria
  ak820 luzes                     mostra o que as luzes estão exibindo, sem gravar nada
  ak820 relogio                   acerta o relógio do teclado pela hora do Mac
  ak820 luz <efeito> [opções]     grava um efeito de luz no teclado

Opções de luz:
  --cor RRGGBB     cor (padrão ffffff)
  --brilho 0-5     padrão 5
  --velocidade 0-5 padrão 3
  --direcao left|down|up|right
  --arco-iris      cores variadas

Efeitos: \(Effect.allCases.map(\.name).joined(separator: ", "))
"""

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

func parseLighting(_ arguments: [String]) -> Lighting {
    guard let name = arguments.first else { fail(usage) }
    guard let effect = Effect(name: name) else { fail("Efeito desconhecido: \(name)\n\n\(usage)") }
    var color = RGB(red: 255, green: 255, blue: 255)
    var rainbow = false
    var brightness: UInt8 = 5
    var speed: UInt8 = 3
    var direction = Direction.left

    var rest = arguments.dropFirst()
    while let option = rest.popFirst() {
        if option == "--arco-iris" { rainbow = true; continue }
        guard let value = rest.popFirst() else { fail("Falta o valor de \(option).") }
        func level() -> UInt8 {
            guard let n = UInt8(value), Lighting.levels.contains(n) else { fail("\(option) vai de 0 a 5.") }
            return n
        }
        switch option {
        case "--cor":
            guard let parsed = RGB(hex: value) else { fail("Cor inválida: \(value). Use RRGGBB.") }
            color = parsed
        case "--brilho": brightness = level()
        case "--velocidade": speed = level()
        case "--direcao":
            switch value {
            case "left": direction = .left
            case "down": direction = .down
            case "up": direction = .up
            case "right": direction = .right
            default: fail("Direção inválida: \(value).")
            }
        default: fail("Opção desconhecida: \(option)")
        }
    }
    return Lighting(effect: effect, color: color, rainbow: rainbow,
                    brightness: brightness, speed: speed, direction: direction)
}

let arguments = Array(CommandLine.arguments.dropFirst())
do {
    switch arguments.first {
    case "info":
        _ = try USBTransport()
        print("AK820 Pro conectado por USB (0c45:800a), canal de controle acessível.")
    case "bateria":
        let reply = try Keyboard(transport: USBTransport()).batteryReply()
        let bytes = reply.prefix(8).map { String(format: "%02x", $0) }.joined(separator: " ")
        if reply[0] == 0x20, reply[1] == 0x01, (1...100).contains(reply[3]) {
            print("Bateria: \(reply[3])%")
        } else {
            print("O teclado não informou uma porcentagem (resposta: \(bytes)).")
        }
    case "luzes":
        switch try Keyboard(transport: USBTransport()).readLights() {
        case .off: print("Apagadas.")
        case let .uniform(c): print(String(format: "Cor fixa: %02x%02x%02x", c.red, c.green, c.blue))
        case .perKey: print("Cor por tecla.")
        case .moving: print("Efeito em movimento.")
        }
    case "relogio":
        try Keyboard(transport: USBTransport()).setClock()
        print("Relógio acertado; o teclado confirmou.")
    case "luz":
        let lighting = parseLighting(Array(arguments.dropFirst()))
        try Keyboard(transport: USBTransport()).apply(lighting)
        print("Efeito \(lighting.effect.name) gravado; o teclado confirmou.")
    case nil, "ajuda", "--help", "-h":
        print(usage)
    default:
        fail(usage)
    }
} catch {
    fail("\(error)")
}
