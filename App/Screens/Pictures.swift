import CoachCore
import SwiftUI

// Made by docs/art/pictures.js. Change the pictures in site/demo/drawings.js.

/// One area or disc of a picture, in a box of 100 by 100.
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
        case .hills: "Sunny hills"
        case .seaside: "Seaside"
        case .snow: "Snowy peaks"
        case .desert: "Desert"
        case .city: "City at night"
        case .moon: "The Moon"
        }
    }

    var look: Look {
        switch self {
        case .hills: Look(
            sky: Color(hex: 0xFBE9C6), sun: Color(hex: 0xF2C879), far: Color(hex: 0x9DB98E),
            near: Color(hex: 0x5F8A63), deep: Color(hex: 0x2F5D46)
        )
        case .seaside: Look(
            sky: Color(hex: 0xFCE6CF), sun: Color(hex: 0xF4A973), far: Color(hex: 0x86C1C0),
            near: Color(hex: 0x3F8F99), deep: Color(hex: 0x23565F)
        )
        case .snow: Look(
            sky: Color(hex: 0xDCE8F1), sun: Color(hex: 0xF8E2B0), far: Color(hex: 0xB7CBDC),
            near: Color(hex: 0x86A6C0), deep: Color(hex: 0x38566F)
        )
        case .desert: Look(
            sky: Color(hex: 0xFBDDB0), sun: Color(hex: 0xE98F55), far: Color(hex: 0xE3AC72),
            near: Color(hex: 0xC47E4C), deep: Color(hex: 0x74402A)
        )
        case .city: Look(
            sky: Color(hex: 0x2A3564), sun: Color(hex: 0xFBE7AE), far: Color(hex: 0x46548F),
            near: Color(hex: 0x2F3B70), deep: Color(hex: 0x1B2349), isNight: true
        )
        case .moon: Look(
            sky: Color(hex: 0x171B30), sun: Color(hex: 0x6DAFD4), far: Color(hex: 0xB1B3C0),
            near: Color(hex: 0x838698), deep: Color(hex: 0x3D4053), land: Color(hex: 0x8CC29A), isNight: true
        )
        }
    }

    var pieces: [Piece] {
        switch self {
        case .hills: []
        case .seaside: [
            Piece(0x6B4A35, [49, 12, 52, 12, 52, 80, 49, 80]),
            Piece(0xFFFDF8, [55, 16, 88, 70, 55, 70]),
            Piece(0xF3D9BC, [46, 26, 46, 70, 20, 70]),
            Piece(0xC2603A, [52, 12, 66, 7, 52, 3]),
            Piece(0xC2603A, [12, 76, 92, 76, 80, 96, 24, 96]),
            Piece(0x9C4629, [16, 83, 88, 83, 80, 96, 24, 96]),
        ]
        case .snow: [
            Piece(0x7C93AB, [62, 34, 112, 104, 16, 104]),
            Piece(0xFFFDF8, [62, 34, 78, 56, 69, 53, 62, 62, 55, 53, 47, 57]),
            Piece(0x5F7890, [26, 8, 78, 104, -26, 104]),
            Piece(0x6E88A1, [26, 8, 30, 104, -26, 104]),
            Piece(0xFFFDF8, [26, 8, 43, 39, 34, 35, 27, 46, 18, 35, 9, 39]),
        ]
        case .desert: [
            Piece(0x3F7356, [44, 22, 58, 22, 58, 100, 44, 100]),
            Piece(0x3F7356, [51, 22, 7]),
            Piece(0x3F7356, [26, 58, 48, 58, 48, 68, 26, 68]),
            Piece(0x3F7356, [21, 42, 31, 42, 31, 63, 21, 63]),
            Piece(0x3F7356, [26, 42, 5]),
            Piece(0x3F7356, [26, 63, 5]),
            Piece(0x3F7356, [54, 46, 75, 46, 75, 56, 54, 56]),
            Piece(0x3F7356, [70, 28, 80, 28, 80, 51, 70, 51]),
            Piece(0x3F7356, [75, 28, 5]),
            Piece(0x3F7356, [75, 51, 5]),
            Piece(0x5C9272, [47, 24, 50, 24, 50, 96, 47, 96]),
            Piece(0xE0718C, [51, 14, 5]),
        ]
        case .city: [
            Piece(0x1B2349, [-8, 52, 20, 52, 20, 104, -8, 104]),
            Piece(0x222C59, [22, 14, 50, 14, 50, 104, 22, 104]),
            Piece(0x222C59, [35, 0, 37, 0, 37, 14, 35, 14]),
            Piece(0x1B2349, [52, 38, 80, 38, 80, 104, 52, 104]),
            Piece(0x222C59, [82, 60, 106, 60, 106, 104, 82, 104]),
            Piece(0xFBD98A, [-3, 59, 1, 59, 1, 64, -3, 64]),
            Piece(0xFBD98A, [11, 59, 15, 59, 15, 64, 11, 64]),
            Piece(0xFBD98A, [-3, 69, 1, 69, 1, 74, -3, 74]),
            Piece(0xFBD98A, [4, 69, 8, 69, 8, 74, 4, 74]),
            Piece(0xFBD98A, [-3, 79, 1, 79, 1, 84, -3, 84]),
            Piece(0xFBD98A, [4, 79, 8, 79, 8, 84, 4, 84]),
            Piece(0xFBD98A, [11, 79, 15, 79, 15, 84, 11, 84]),
            Piece(0xFBD98A, [34, 21, 38, 21, 38, 26, 34, 26]),
            Piece(0xFBD98A, [41, 21, 45, 21, 45, 26, 41, 26]),
            Piece(0xFBD98A, [27, 31, 31, 31, 31, 36, 27, 36]),
            Piece(0xFBD98A, [41, 31, 45, 31, 45, 36, 41, 36]),
            Piece(0xFBD98A, [27, 41, 31, 41, 31, 46, 27, 46]),
            Piece(0xFBD98A, [34, 41, 38, 41, 38, 46, 34, 46]),
            Piece(0xFBD98A, [34, 51, 38, 51, 38, 56, 34, 56]),
            Piece(0xFBD98A, [41, 51, 45, 51, 45, 56, 41, 56]),
            Piece(0xFBD98A, [27, 61, 31, 61, 31, 66, 27, 66]),
            Piece(0xFBD98A, [34, 61, 38, 61, 38, 66, 34, 66]),
            Piece(0xFBD98A, [27, 71, 31, 71, 31, 76, 27, 76]),
            Piece(0xFBD98A, [34, 71, 38, 71, 38, 76, 34, 76]),
            Piece(0xFBD98A, [41, 71, 45, 71, 45, 76, 41, 76]),
            Piece(0xFBD98A, [57, 45, 61, 45, 61, 50, 57, 50]),
            Piece(0xFBD98A, [64, 45, 68, 45, 68, 50, 64, 50]),
            Piece(0xFBD98A, [64, 55, 68, 55, 68, 60, 64, 60]),
            Piece(0xFBD98A, [71, 55, 75, 55, 75, 60, 71, 60]),
            Piece(0xFBD98A, [57, 65, 61, 65, 61, 70, 57, 70]),
            Piece(0xFBD98A, [71, 65, 75, 65, 75, 70, 71, 70]),
            Piece(0xFBD98A, [57, 75, 61, 75, 61, 80, 57, 80]),
            Piece(0xFBD98A, [64, 75, 68, 75, 68, 80, 64, 80]),
            Piece(0xFBD98A, [71, 75, 75, 75, 75, 80, 71, 80]),
            Piece(0xFBD98A, [87, 67, 91, 67, 91, 72, 87, 72]),
            Piece(0xFBD98A, [87, 77, 91, 77, 91, 82, 87, 82]),
            Piece(0xFBD98A, [94, 77, 98, 77, 98, 82, 94, 82]),
        ]
        case .moon: [
            Piece(0xC2603A, [34, 62, 18, 88, 34, 84]),
            Piece(0xC2603A, [62, 62, 78, 88, 62, 84]),
            Piece(0xF2C879, [40, 88, 56, 88, 48, 104]),
            Piece(0xFFFDF8, [48, 8, 58, 26, 63, 48, 62, 88, 34, 88, 33, 48, 38, 26]),
            Piece(0xC2603A, [48, 8, 58, 26, 38, 26]),
            Piece(0x2A3564, [48, 48, 9]),
            Piece(0x86C1C0, [48, 48, 6]),
        ]
        }
    }
}

extension Visitor {
    var name: String {
        switch self {
        case .balloon: "a hot air balloon"
        case .birds: "three birds"
        case .kite: "a kite"
        }
    }

    /// The middle of the picture, from 0 to 1.
    var spot: CGPoint {
        switch self {
        case .balloon: CGPoint(x: 0.3, y: 0.3)
        case .birds: CGPoint(x: 0.47, y: 0.2)
        case .kite: CGPoint(x: 0.73, y: 0.43)
        }
    }

    var pieces: [Piece] {
        switch self {
        case .balloon: [
            Piece(0xC2603A, [50, 36, 34]),
            Piece(0xC2603A, [20, 52, 80, 52, 60, 76, 40, 76]),
            Piece(0xF2C879, [50, 36, 17]),
            Piece(0xF2C879, [34, 36, 66, 36, 56, 76, 44, 76]),
            Piece(0xF2C879, [40, 10, 60, 10, 66, 36, 34, 36]),
            Piece(0x6B4A35, [41, 76, 43, 76, 45, 86, 43, 86]),
            Piece(0x6B4A35, [57, 76, 59, 76, 57, 86, 55, 86]),
            Piece(0x6B4A35, [41, 85, 59, 85, 56, 99, 44, 99]),
        ]
        case .birds: [
            Piece(0x8C8474, [0, 40, 11, 32, 25, 43, 25, 47, 11, 37]),
            Piece(0x8C8474, [50, 40, 39, 32, 25, 43, 25, 47, 39, 37]),
            Piece(0x8C8474, [50, 16.4, 59.2, 9.7, 71, 18.9, 71, 22.3, 59.2, 13.9]),
            Piece(0x8C8474, [92, 16.4, 82.8, 9.7, 71, 18.9, 71, 22.3, 82.8, 13.9]),
            Piece(0x8C8474, [58, 58.8, 65.5, 53.4, 75, 60.8, 75, 63.6, 65.5, 56.8]),
            Piece(0x8C8474, [92, 58.8, 84.5, 53.4, 75, 60.8, 75, 63.6, 84.5, 56.8]),
        ]
        case .kite: [
            Piece(0xE0718C, [56, 2, 84, 30, 56, 62, 28, 30]),
            Piece(0xF2C879, [56, 2, 84, 30, 56, 30]),
            Piece(0xF2C879, [28, 30, 56, 30, 56, 62]),
            Piece(0xFFFDF8, [55, 62, 57, 62, 44, 98, 42, 97]),
            Piece(0xE0718C, [44, 74, 58, 80, 58, 72, 44, 82]),
        ]
        }
    }
}

extension Coat {
    var name: String { rawValue.capitalized }

    var color: Color {
        switch self {
        case .forest: Color(hex: 0x2F5D46)
        case .clay: Color(hex: 0x8F4630)
        case .ocean: Color(hex: 0x285C78)
        case .plum: Color(hex: 0x6A3F62)
        }
    }
}
