import Foundation
import Observation


@MainActor @Observable final class PuzzleStore {
    static let shared = PuzzleStore()
    var puzzles: [Puzzle] = []
    var recent: [String] = []
    private let file: URL
    init() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        file = dir.appendingPathComponent("colorbloom.json")
        if let data = try? Data(contentsOf: file), let saved = try? JSONDecoder().decode(Snapshot.self, from: data) {
            puzzles = saved.puzzles; recent = saved.recent
        } else { puzzles = Self.samples; save() }
    }
    func save() { try? JSONEncoder().encode(Snapshot(puzzles: puzzles, recent: recent)).write(to: file, options: .atomic) }
    func update(_ puzzle: Puzzle) { if let i = puzzles.firstIndex(where: {$0.id == puzzle.id}) { puzzles[i] = puzzle } else { puzzles.insert(puzzle, at: 0) }; recent.removeAll{$0 == puzzle.id}; recent.insert(puzzle.id, at: 0); save() }
    func delete(_ id: String) { puzzles.removeAll{$0.id == id}; recent.removeAll{$0 == id}; save() }
    func rename(_ id: String, to title: String) { guard let i = puzzles.firstIndex(where: {$0.id == id}) else{return}; puzzles[i].title = title; save() }
    private struct Snapshot: Codable { var puzzles: [Puzzle]; var recent: [String] }
    static let samples: [Puzzle] = [
        sample("Sunny Garden", "Flowers", seed: 2), sample("Little Fox", "Cute animals", seed: 7), sample("Ocean Friends", "Ocean life", seed: 12), sample("Sweet Treats", "Food", seed: 19), sample("Dream House", "Houses", seed: 24), sample("Moon Voyage", "Space", seed: 31), sample("Wild Meadow", "Landscapes", seed: 37), sample("Puppy Parade", "Dogs and cats", seed: 43), sample("Magic Mushrooms", "Fantasy", seed: 51), sample("Spring Garden", "Seasonal", seed: 58)
    ]
    static func sample(_ title: String, _ category: String, seed: Int) -> Puzzle {
        let width = 16
        let height = 16
        var cells: [Cell] = []
        cells.reserveCapacity(width * height)
        for y in 0..<height {
            for x in 0..<width {
                let color = PixelArtwork.color(x: x, y: y, category: category)
                cells.append(Cell(x: x, y: y, region: y * width + x, color: color))
            }
        }
        let palette = PixelArtwork.palette.enumerated().map { PaletteColor(id: $0.offset, hex: $0.element) }
        return Puzzle(id: "sample-\(seed)", title: title, category: category, width: width, height: height, cells: cells, palette: palette)
    }
}
