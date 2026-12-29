// Writes App/Screens/Pictures.swift from the drawings of the demo, so both look the same.
const fs = require('fs'), path = require('path'), root = path.join(__dirname, '../..')
const { PLACES, VISITORS, COSTUMES, TITLES, RANKS, COIN, CHEST } = new Function(fs.readFileSync(path.join(root, 'site/demo/drawings.js'), 'utf8') + ';return { PLACES, VISITORS, COSTUMES, TITLES, RANKS, COIN, CHEST }')()
const hex = color => '0x' + color.slice(1)
const list = (art, tab) => art.length ? `[\n${art.map(([color, ...n]) => `${tab}    Piece(${hex(color)}, [${n.join(', ')}]),`).join('\n')}\n${tab}]` : '[]'
const cases = (all, value) => Object.keys(all).map(key => `        case .${key}: ${value(all[key])}`).join('\n')
fs.writeFileSync(path.join(root, 'App/Screens/Pictures.swift'), `import CoachCore
import SwiftUI

// Made by docs/art/pictures.js. Change the pictures in site/demo/drawings.js.

/// One area or disc of a picture. Places and visitors have a box of 100 by 100. The one of
/// a costume is 240 by 360 and starts 80 above the gatekeeper.
struct Piece {
    let color: UInt32
    /// Three numbers are the middle and the radius of a disc, more are the corners of an area.
    let numbers: [Double]

    init(_ color: UInt32, _ numbers: [Double]) {
        self.color = color
        self.numbers = numbers
    }
}

extension Place {
    struct Look {
        let sky, sun, far, near, deep: Color
        /// What covers a part of the sun, for the Earth.
        var land: Color?
        var isNight = false
    }

    var name: String {
        switch self {
${cases(PLACES, p => `"${p.name}"`)}
        }
    }

    var look: Look {
        switch self {
${cases(PLACES, p => `Look(
            sky: Color(hex: ${hex(p.sky)}), sun: Color(hex: ${hex(p.sun)}), far: Color(hex: ${hex(p.far)}),
            near: Color(hex: ${hex(p.near)}), deep: Color(hex: ${hex(p.deep)})${p.land ? `, land: Color(hex: ${hex(p.land)})` : ''}${p.isNight ? ', isNight: true' : ''}
        )`)}
        }
    }

    var pieces: [Piece] {
        switch self {
${cases(PLACES, p => list(p.art, '        '))}
        }
    }
}

extension Visitor {
    var name: String {
        switch self {
${Visitors((v) => `"${v.name}"`)}
        }
    }

    /// The middle of the picture, from 0 to 1.
    var spot: CGPoint {
        switch self {
${Visitors((v) => `CGPoint(x: ${v.x}, y: ${v.y})`)}
        }
    }

    var pieces: [Piece] {
        switch self {
${Visitors((v) => list(v.art, '        '))}
        }
    }
}

extension Rank {
    var name: String {
        switch self {
${Object.entries(RANKS).map(([key, k]) => `        case .${key}: "${k.name}"`).join('\n')}
        }
    }

    var color: Color {
        switch self {
${Object.entries(RANKS).map(([key, k]) => `        case .${key}: Color(hex: ${hex(k.color)})`).join('\n')}
        }
    }
}

enum Treasure {
    static let coin: [Piece] = ${list(COIN, '    ').trim()}
    static let chest: [Piece] = ${list(CHEST, '    ').trim()}
}

extension Honor {
    var name: String {
        switch self {
${TITLES.map(t => `        case .${t.metal}: "${t.name}"`).join('\n')}
        }
    }

    /// What the gatekeeper says to it.
    var praise: String {
        switch self {
${TITLES.map(t => `        case .${t.metal}: "${t.praise}"`).join('\n')}
        }
    }
}

extension Costume {
    var name: String {
        switch self {
${cases(COSTUMES, c => `"${c.name}"`)}
        }
    }

    /// The color around the eyes, if it is not the one of the body.
    var mask: Color? {
        switch self {
${Object.entries(COSTUMES).filter(([, c]) => c.mask).map(([key, c]) => `        case .${key}: Color(hex: ${hex(c.mask)})`).join('\n')}
        default: nil
        }
    }
${[['back', 'Behind the body.'], ['suit', 'On the body and under the face, cut to the shape of the body.'], ['front', 'Over everything.']].map(([part, note]) => `
    /// ${note}
    var ${part}: [Piece] {
        switch self {
${cases(COSTUMES, c => list(c[part], '        '))}
        }
    }
`).join('')}}
`)
function Visitors(value) { return cases({ balloon: VISITORS[0], birds: VISITORS[1], kite: VISITORS[2] }, value) }
