import Foundation

/// Builds the small, hand-shaped pixel sprites used by the free starter gallery.
enum PixelArtwork {
    static let palette: [UInt32] = [
        0xF8F2E5, 0x34364A, 0xE8754F, 0xF2C45C,
        0xE887A5, 0x72A978, 0x64B6C8, 0x9078C4
    ]

    static func color(x: Int, y: Int, category: String) -> Int {
        let name = category.lowercased()
        if name.contains("flower") || name.contains("garden") || name.contains("season") { return flower(x, y) }
        if name.contains("dog") || name.contains("cat") || name.contains("animal") || name.contains("fox") { return animal(x, y) }
        if name.contains("ocean") { return fish(x, y) }
        if name.contains("food") || name.contains("dessert") { return cupcake(x, y) }
        if name.contains("house") { return house(x, y) }
        if name.contains("space") { return rocket(x, y) }
        if name.contains("landscape") { return landscape(x, y) }
        if name.contains("fantasy") { return mushrooms(x, y) }
        return flower(x, y)
    }

    private static func edge(_ shape: (Int, Int) -> Bool, _ x: Int, _ y: Int) -> Bool {
        shape(x, y) && (!shape(x - 1, y) || !shape(x + 1, y) || !shape(x, y - 1) || !shape(x, y + 1))
    }
    private static func flower(_ x: Int, _ y: Int) -> Int {
        let petals: (Int, Int) -> Bool = { x, y in
            let centers = [(8, 3), (11, 5), (10, 8), (6, 8), (5, 5)]
            return centers.contains { (x - $0.0) * (x - $0.0) + (y - $0.1) * (y - $0.1) <= 5 }
        }
        let center = (x - 8) * (x - 8) + (y - 6) * (y - 6) <= 3
        let stem = (x == 7 || x == 8) && y >= 8 && y <= 14
        let leaf = (y == 10 && (x == 5 || x == 6 || x == 9 || x == 10)) || (y == 11 && (x == 6 || x == 9))
        if center { return 3 }
        if edge(petals, x, y) { return 1 }
        if petals(x, y) { return 4 }
        if leaf { return 5 }
        if stem { return 1 }
        return 0
    }
    private static func animal(_ x: Int, _ y: Int) -> Int {
        let head: (Int, Int) -> Bool = { x, y in abs(x - 8) <= 5 && y >= 5 && y <= 12 && abs(x - 8) + abs(y - 8) <= 8 }
        let ears = (y >= 2 && y <= 6 && ((x >= 3 && x <= 6 && x + y <= 10) || (x >= 10 && x <= 13 && x - y >= 5)))
        let silhouette = head(x, y) || ears
        if (x == 6 || x == 10) && y == 7 { return 1 }
        if (x == 5 || x == 11) && y == 9 { return 4 }
        if y >= 9 && y <= 11 && x >= 7 && x <= 9 { return 0 }
        if silhouette && (edge(head, x, y) || edge({ ex, ey in
            ey >= 2 && ey <= 6 && ((ex >= 3 && ex <= 6 && ex + ey <= 10) || (ex >= 10 && ex <= 13 && ex - ey >= 5))
        }, x, y)) { return 1 }
        return silhouette ? 2 : 0
    }
    private static func fish(_ x: Int, _ y: Int) -> Int {
        let body: (Int, Int) -> Bool = { x, y in x >= 4 && x <= 12 && abs(y - 8) <= (x < 6 || x > 10 ? 2 : 3) }
        let tail = x >= 2 && x <= 5 && abs(y - 8) <= (5 - x)
        let fin = (y >= 4 && y <= 6 && x >= 7 && x <= 9 && x + y <= 15)
        if x == 10 && y == 7 { return 1 }
        if edge(body, x, y) || (tail && (x == 2 || y == 6 || y == 10)) { return 1 }
        if fin { return 3 }
        if tail { return 3 }
        if body(x, y) { return (x == 7 && y % 2 == 0) ? 4 : 6 }
        return 0
    }
    private static func cupcake(_ x: Int, _ y: Int) -> Int {
        let icing: (Int, Int) -> Bool = { x, y in
            ((x - 8) * (x - 8) + (y - 5) * (y - 5) <= 13) ||
            ((x - 5) * (x - 5) + (y - 7) * (y - 7) <= 7) ||
            ((x - 11) * (x - 11) + (y - 7) * (y - 7) <= 7)
        }
        let base = y >= 8 && y <= 13 && x >= 5 + (y - 8) / 3 && x <= 11 - (y - 8) / 3
        if x == 8 && y == 2 { return 2 }
        if edge(icing, x, y) || (base && (y == 8 || x == 5 + (y - 8) / 3 || x == 11 - (y - 8) / 3)) { return 1 }
        if icing(x, y) { return 4 }
        if base { return (y == 10 && (x == 7 || x == 9)) ? 1 : 3 }
        return 0
    }
    private static func house(_ x: Int, _ y: Int) -> Int {
        let roof: (Int, Int) -> Bool = { x, y in y >= 3 && y <= 8 && abs(x - 8) <= y - 2 }
        let walls = x >= 4 && x <= 11 && y >= 8 && y <= 14
        if edge(roof, x, y) || (walls && (x == 4 || x == 11 || y == 14)) { return 1 }
        if roof(x, y) { return 7 }
        if walls {
            if (x == 5 || x == 6 || x == 9 || x == 10) && y >= 9 && y <= 10 { return 6 }
            if x >= 7 && x <= 8 && y >= 11 { return 2 }
            return 3
        }
        return 0
    }
    private static func rocket(_ x: Int, _ y: Int) -> Int {
        let body: (Int, Int) -> Bool = { x, y in y >= 4 && y <= 11 && x >= 6 && x <= 9 }
        let nose: (Int, Int) -> Bool = { px, py in py >= 2 && py <= 5 && abs(px - 7) <= py - 2 }
        let fins = y >= 9 && y <= 12 && ((x >= 4 && x <= 6 && x + y <= 18) || (x >= 9 && x <= 11 && x - y >= -3))
        if (x == 2 && y == 4) || (x == 12 && y == 6) || (x == 4 && y == 13) { return 3 }
        if x >= 7 && x <= 8 && y >= 6 && y <= 7 { return 6 }
        if edge(body, x, y) || edge(nose, x, y) || (fins && (x == 4 || x == 11 || y == 12)) { return 1 }
        if body(x, y) || nose(x, y) { return 4 }
        if fins { return 6 }
        if y >= 12 && y <= 14 && x >= 7 && x <= 8 { return 2 }
        return 0
    }
    private static func landscape(_ x: Int, _ y: Int) -> Int {
        let sun = (x - 12) * (x - 12) + (y - 4) * (y - 4) <= 5
        let mountainA = y >= 7 && y >= 14 - abs(x - 5)
        let mountainB = y >= 8 && y >= 15 - abs(x - 11)
        let water = y >= 12
        if sun { return edge({ px, py in (px - 12) * (px - 12) + (py - 4) * (py - 4) <= 5 }, x, y) ? 1 : 3 }
        if mountainA || mountainB {
            if (mountainA && y == 14 - abs(x - 5)) || (mountainB && y == 15 - abs(x - 11)) { return 1 }
            return ((mountainA && x == 5) || (mountainB && x == 11)) ? 0 : 5
        }
        if water { return y % 3 == 0 ? 6 : 0 }
        return 0
    }
    private static func mushrooms(_ x: Int, _ y: Int) -> Int {
        let capA: (Int, Int) -> Bool = { x, y in y >= 4 && y <= 8 && abs(x - 6) <= 5 - abs(y - 6) }
        let capB: (Int, Int) -> Bool = { x, y in y >= 7 && y <= 10 && abs(x - 11) <= 4 - abs(y - 8) }
        let stemA = x >= 5 && x <= 7 && y >= 8 && y <= 13
        let stemB = x >= 10 && x <= 12 && y >= 10 && y <= 14
        if edge(capA, x, y) || edge(capB, x, y) { return 1 }
        if capA(x, y) { return (x == 5 && y == 6) || (x == 7 && y == 5) ? 3 : 2 }
        if capB(x, y) { return (x == 10 && y == 8) ? 3 : 7 }
        if stemA || stemB { return 0 }
        if y == 14 && x >= 3 && x <= 13 { return 5 }
        return 0
    }
}
