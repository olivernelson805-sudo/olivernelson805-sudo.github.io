import SwiftUI
import CoreGraphics

struct PaletteColor: Codable, Identifiable, Hashable {
    var id: Int
    var hex: UInt32
    var color: Color { Color(red: Double((hex >> 16) & 255)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255) }
}
struct Cell: Codable, Hashable { var x: Int; var y: Int; var region: Int; var color: Int }
struct Puzzle: Codable, Identifiable, Hashable {
    var id: String
    var title: String
    var category: String
    var width: Int
    var height: Int
    var cells: [Cell]
    var palette: [PaletteColor]
    var completed: Set<Int> = []
    var createdAt: Date = .now
    var daily: Bool = false
    var progress: Double { let total = Set(cells.map(\.region)).count; return total == 0 ? 0 : Double(completed.count) / Double(total) }
}
