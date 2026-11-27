import SwiftUI
import UIKit

struct GameView: View {
    let puzzleID: String
    @State private var store = PuzzleStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var puzzle: Puzzle?
    @State private var selectedColor: Int?
    @State private var zoom: CGFloat = 1
    @State private var undoStack: [Set<Int>] = []
    @State private var autoAdvance = true
    @State private var showReset = false
    @State private var hintRegion: Int?
    @State private var exportImage: UIImage?
    @State private var showExportSheet = false
    @State private var showConfetti = false
    @State private var celebrated = false

    var body: some View {
        ZStack {
            Color(red: 0.965, green: 0.957, blue: 0.925).ignoresSafeArea()
            if let current = puzzle {
                VStack(spacing: 14) {
                    HStack {
                        Button { dismiss() } label: { Image(systemName: "chevron.left").font(.headline).foregroundStyle(.white).frame(width: 45, height: 45).background(.black, in: Circle()) }
                        Spacer()
                        VStack(spacing: 2) { Text(current.title).font(.system(size: 19, weight: .bold, design: .monospaced)).foregroundStyle(.black); Text("\(Int(current.progress * 100))% complete").font(.caption).foregroundStyle(Color(red:0.28,green:0.29,blue:0.32)) }
                        Spacer()
                        Menu {
                            Button("Undo", systemImage: "arrow.uturn.backward") { undo() }
                            Button("Hint", systemImage: "lightbulb") { hint() }
                            Button("Export pixel art", systemImage: "square.and.arrow.up") { exportPixelArt() }
                            Button("Reset picture", systemImage: "arrow.counterclockwise", role: .destructive) { showReset = true }
                            Toggle("Auto advance", isOn: $autoAdvance)
                        } label: { Image(systemName: "ellipsis").font(.headline).foregroundStyle(.white).frame(width: 45, height: 45).background(.black, in: Circle()) }
                    }
                    GeometryReader { geo in
                        let side = min(geo.size.width, geo.size.height)
                        ZStack {
                            RoundedRectangle(cornerRadius: 4).fill(.white).overlay(RoundedRectangle(cornerRadius: 4).stroke(Color(red:0.20,green:0.22,blue:0.30),lineWidth:3)).shadow(color: .black.opacity(0.12), radius: 6, y: 4)
                            Canvas { ctx, size in
                                let cw = size.width / CGFloat(current.width), ch = size.height / CGFloat(current.height)
                                for cell in current.cells {
                                    let rect = CGRect(x: CGFloat(cell.x) * cw, y: CGFloat(cell.y) * ch, width: cw + 0.4, height: ch + 0.4)
                                    if current.completed.contains(cell.region) {
                                        ctx.fill(Path(rect), with: .color(current.palette[cell.color].color))
                                    } else {
                                        ctx.fill(Path(rect), with: .color(.white))
                                        ctx.stroke(Path(rect), with: .color(Color.black.opacity(0.34)), lineWidth: 0.65)
                                        if selectedColor == cell.color {
                                            let selectedRect = rect.insetBy(dx: 1.5, dy: 1.5)
                                            ctx.fill(Path(selectedRect), with: .color(Color(red: 0.91, green: 0.23, blue: 0.22).opacity(0.28)))
                                            ctx.stroke(Path(selectedRect), with: .color(Color(red: 0.80, green: 0.16, blue: 0.16).opacity(0.9)), lineWidth: 1.4)
                                        } else if hintRegion == cell.region {
                                            ctx.fill(Path(rect.insetBy(dx: 1, dy: 1)), with: .color(Color.yellow.opacity(0.72)))
                                        }
                                    }
                                }
                                let groups = Dictionary(grouping: current.cells.filter { !current.completed.contains($0.region) }, by: \.region)
                                for (_, cells) in groups {
                                    guard let cell = cells.first else { continue }
                                    let p = CGPoint(x: (CGFloat(cell.x) + 0.5) * cw, y: (CGFloat(cell.y) + 0.5) * ch)
                                    let label = Text("\(cell.color + 1)").font(.system(size: min(12, max(7, cw * 0.46)), weight: .bold, design: .rounded)).foregroundColor(.black.opacity(0.72))
                                    ctx.draw(ctx.resolve(label), at: p)
                                }
                            }
                            .padding(14).scaleEffect(zoom).clipShape(RoundedRectangle(cornerRadius: 4))
                                        }
                        .frame(width: side, height: side)
                        .position(x: geo.size.width / 2, y: geo.size.height / 2)
                        .contentShape(Rectangle())
                        .gesture(MagnifyGesture().onChanged { zoom = max(1, min(3, $0.magnification)) })
                        .simultaneousGesture(SpatialTapGesture(coordinateSpace: .named("puzzleBoard")).onEnded { event in
                            let boardOriginX = (geo.size.width - side) / 2
                            let boardOriginY = (geo.size.height - side) / 2
                            let boardX = event.location.x - boardOriginX
                            let boardY = event.location.y - boardOriginY
                            let unscaledX = (boardX - side / 2) / zoom + side / 2 - 14
                            let unscaledY = (boardY - side / 2) / zoom + side / 2 - 14
                            let cw = (side - 28) / CGFloat(current.width)
                            let ch = (side - 28) / CGFloat(current.height)
                            let x = Int(floor(unscaledX / cw))
                            let y = Int(floor(unscaledY / ch))
                            guard x >= 0, x < current.width, y >= 0, y < current.height else { return }
                            let index = y * current.width + x
                            if current.cells.indices.contains(index) { tap(current.cells[index]) }
                        })
                    }
                    .coordinateSpace(name: "puzzleBoard")
                    HStack {
                        VStack(alignment: .leading, spacing: 2) { Text(selectedColor.map { "Color \($0 + 1)" } ?? "Choose a color").font(.system(size: 14, weight: .bold, design: .monospaced)).foregroundStyle(.black); Text("Tap matching numbered areas").font(.caption2).foregroundStyle(Color(red:0.28,green:0.29,blue:0.32)) }
                        Spacer()
                        Button { zoom = max(1, zoom - 0.25) } label: { Image(systemName: "minus.magnifyingglass") }
                        Button { zoom = min(3, zoom + 0.25) } label: { Image(systemName: "plus.magnifyingglass") }
                    }.padding(.horizontal, 4)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(current.palette) { color in
                                let remaining = current.cells.filter { $0.color == color.id && !current.completed.contains($0.region) }.count
                                Button(action: { selectedColor = color.id; hintRegion = nil }) {
                                    VStack(spacing: 5) {
                                        Rectangle().fill(color.color).overlay(Rectangle().stroke(selectedColor == color.id ? Color.primary : Color.black.opacity(0.28), lineWidth: selectedColor == color.id ? 4 : 2)).frame(width: 48, height: 48)
                                        Text("\(color.id + 1)").font(.caption.bold()).foregroundStyle(.black)
                                        Text("\(remaining)").font(.system(size: 10, weight: .medium)).foregroundStyle(Color(red:0.28,green:0.29,blue:0.32))
                                    }.frame(width: 59).padding(.vertical, 8).background(selectedColor == color.id ? .white : .clear, in: RoundedRectangle(cornerRadius: 3))
                                }.buttonStyle(.plain).opacity(remaining == 0 ? 0.42 : 1).disabled(remaining == 0)
                            }
                        }
                    }
                }.padding(.horizontal, 22).padding(.top, 8).padding(.bottom, 16)
            }
            if showConfetti {
                PixelConfettiOverlay { withAnimation(.easeOut(duration: 0.35)) { showConfetti = false } }
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        .navigationBarBackButtonHidden()
        .sheet(isPresented: $showExportSheet, onDismiss: { exportImage = nil }) {
            if let exportImage {
                PixelArtExportSheet(image: exportImage, title: puzzle?.title ?? "Pixel art") {
                    showExportSheet = false
                }
            }
        }
        .alert("Start over?", isPresented: $showReset) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) { puzzle?.completed = []; celebrated = false; showConfetti = false; persist() }
        } message: { Text("All coloring progress for this picture will be cleared.") }
        .onAppear {
            puzzle = store.puzzles.first { $0.id == puzzleID }
            selectedColor = puzzle?.palette.first?.id
            celebrated = puzzle?.progress == 1
        }
    }
    private func tap(_ cell: Cell) {
        TapSoundPlayer.shared.play()
        guard var p = puzzle, let selectedColor, !p.completed.contains(cell.region), cell.color == selectedColor else { return }
        undoStack.append(p.completed)
        withAnimation(.easeInOut(duration: 0.22)) { _ = p.completed.insert(cell.region) }
        puzzle = p; persist()
        if p.progress >= 1 && !celebrated {
            celebrated = true
            withAnimation(.easeOut(duration: 0.25)) { showConfetti = true }
        }
        if autoAdvance && p.cells.filter({ $0.color == selectedColor && !p.completed.contains($0.region) }).isEmpty,
           let next = p.palette.first(where: { color in p.cells.contains { $0.color == color.id && !p.completed.contains($0.region) } }) { self.selectedColor = next.id }
    }
    private func exportPixelArt() {
        guard let puzzle else { return }
        let pixelWidth = CGFloat(puzzle.width * 32)
        let pixelHeight = CGFloat(puzzle.height * 32)
        let canvas = PixelExportCanvas(puzzle: puzzle)
            .frame(width: pixelWidth, height: pixelHeight)
        let renderer = ImageRenderer(content: canvas)
        renderer.scale = 1
        exportImage = renderer.uiImage
        showExportSheet = exportImage != nil
    }
    private func persist() { if let puzzle { store.update(puzzle) } }
    private func undo() { guard var p = puzzle, let old = undoStack.popLast() else { return }; p.completed = old; if p.progress < 1 { celebrated = false }; puzzle = p; persist() }
    private func hint() { guard let p = puzzle, let color = selectedColor, let cell = p.cells.first(where: { $0.color == color && !p.completed.contains($0.region) }) else { return }; hintRegion = cell.region; DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { hintRegion = nil } }
}


private struct PixelExportCanvas: View {
    let puzzle: Puzzle
    var body: some View {
        Canvas { context, size in
            let cellWidth = size.width / CGFloat(puzzle.width)
            let cellHeight = size.height / CGFloat(puzzle.height)
            for cell in puzzle.cells where puzzle.completed.contains(cell.region) {
                let rect = CGRect(x: CGFloat(cell.x) * cellWidth, y: CGFloat(cell.y) * cellHeight, width: cellWidth, height: cellHeight)
                context.fill(Path(rect), with: .color(puzzle.palette[cell.color].color))
            }
        }
    }
}

private struct PixelArtExportSheet: View {
    let image: UIImage
    let title: String
    let onDone: () -> Void
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.none)
                    .scaledToFit()
                    .frame(maxHeight: 420)
                    .background(Color.white)
                    .overlay(Rectangle().stroke(Color.black.opacity(0.25), lineWidth: 2))
                ShareLink(item: Image(uiImage: image), preview: SharePreview(title, image: Image(uiImage: image))) {
                    Label("Share or save PNG", systemImage: "square.and.arrow.up")
                        .font(.system(size: 16, weight: .bold, design: .monospaced))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                Text("Only the pixels you’ve filled are included; empty squares stay transparent.")
                    .font(.caption)
                    .foregroundStyle(Color(red:0.28,green:0.29,blue:0.32))
            }
            .padding(24)
            .navigationTitle("Export pixel art")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done", action: onDone) } }
        }
    }
}


private struct PixelConfettiOverlay: View {
    let onDismiss: () -> Void
    @State private var startTime = Date()
    private let colors: [Color] = [.red, .orange, .yellow, .green, .blue, .purple, .pink]

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color.black.opacity(0.20)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onDismiss)
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                    Canvas { context, size in
                        let elapsed = timeline.date.timeIntervalSince(startTime)
                        let height = Double(max(size.height + 32, 1))
                        let width = Double(max(size.width, 1))
                        for index in 0..<120 {
                            let seed = Double(index)
                            let baseX = (seed * 83).truncatingRemainder(dividingBy: width)
                            let speed = 62 + (seed.truncatingRemainder(dividingBy: 5)) * 17
                            let y = CGFloat((seed * 41 + elapsed * speed).truncatingRemainder(dividingBy: height) - 16)
                            let x = CGFloat(baseX + sin(elapsed * 1.7 + seed) * 16)
                            let side = CGFloat(5 + index % 5)
                            let rect = CGRect(x: x, y: y, width: side, height: side)
                            context.fill(Path(rect), with: .color(colors[index % colors.count]))
                        }
                    }
                    .allowsHitTesting(false)
                }
                VStack(spacing: 10) {
                    Text("PIXEL PARTY!")
                        .font(.system(size: 28, weight: .black, design: .monospaced))
                        .foregroundStyle(Color(red: 0.20, green: 0.22, blue: 0.30))
                    Text("Picture complete!")
                        .font(.system(size: 17, weight: .bold, design: .monospaced))
                    Button("Awesome!", action: onDismiss)
                        .font(.system(size: 16, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 22)
                        .padding(.vertical, 11)
                        .background(Color(red: 0.97, green: 0.76, blue: 0.32), in: RoundedRectangle(cornerRadius: 4))
                }
                .padding(24)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(red: 0.20, green: 0.22, blue: 0.30), lineWidth: 3))
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .onAppear {
            startTime = .now
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) { onDismiss() }
        }
    }
}
