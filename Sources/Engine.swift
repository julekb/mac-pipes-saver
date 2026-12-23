import Foundation

/// Integer cell position or direction on the pipe grid.
struct Cell: Hashable {
    var x: Int, y: Int, z: Int
    static func + (a: Cell, b: Cell) -> Cell { Cell(x: a.x + b.x, y: a.y + b.y, z: a.z + b.z) }
    static let directions = [
        Cell(x: 1, y: 0, z: 0), Cell(x: -1, y: 0, z: 0),
        Cell(x: 0, y: 1, z: 0), Cell(x: 0, y: -1, z: 0),
        Cell(x: 0, y: 0, z: 1), Cell(x: 0, y: 0, z: -1)
    ]
    func isPerpendicular(to o: Cell) -> Bool { x * o.x + y * o.y + z * o.z == 0 }
}

enum JointStyle: Int { case mixed = 0, bends, round }

struct Settings {
    var speed = 14.0        // cells per second
    var count = 3           // pipes growing at once
    var thickness = 0.20    // pipe radius, in cells
    var shininess = 0.6     // 0 = matte, 1 = mirror-bright highlights
    var joints = JointStyle.mixed
}

/// One thing to lay down in a cell.
enum Shape {
    case tube(from: Double, to: Double, Cell)   // offsets from the cell centre along a direction
    case bend(from: Cell, to: Cell)
    case ball
    case cap(Cell)                              // rounded end, half a cell along a direction
}

/// A shape plus the part of the cell's time (0...1) during which it appears.
struct Part {
    var shape: Shape
    var start: Double
    var end: Double
}

protocol PipeCanvas: AnyObject {
    /// Adds a piece, hidden until `grow` is called. Returns its index.
    func add(_ shape: Shape, at cell: Cell, color: Int) -> Int
    /// 0 = nothing, 1 = fully laid.
    func grow(_ index: Int, to amount: Double)
    func hide(_ index: Int)
    func reset(size: Cell)
}

/// Decides where the pipes go. Knows nothing about drawing.
final class PipeEngine {
    static let bendRadius = 0.32
    private enum Mode { case growing, holding, draining }

    private struct Pipe {
        var cell: Cell
        var next: Cell
        var color: Int
        var length = 0
        var maxLength: Int
        var parts: [(index: Int, part: Part)] = []
        var time = 0.0
        var dead = false
    }

    private let settings: Settings
    private let colors: Int
    private let size: Cell
    private unowned let canvas: PipeCanvas
    private var used = Set<Cell>()
    private var pipes: [Pipe] = []
    private var mode = Mode.growing
    private var timer = 0.0
    private var pieces = 0
    private var drained = 0

    init(settings: Settings, colors: Int, aspect: Double, canvas: PipeCanvas) {
        self.settings = settings
        self.colors = colors
        self.canvas = canvas
        let width = min(60, max(9, Int((13 * aspect).rounded(.up))))
        size = Cell(x: width, y: 13, z: 11)
        restart()
    }

    private func restart() {
        used.removeAll()
        pipes.removeAll()
        mode = .growing
        timer = 0
        pieces = 0
        drained = 0
        canvas.reset(size: size)
    }

    func step(_ dt: Double) {
        switch mode {
        case .growing: growPipes(dt)
        case .holding:
            timer += dt
            if timer > 3 { mode = .draining; timer = 0 }
        case .draining:
            // Empty the pipes in the order they were laid, over about two seconds.
            timer += dt
            let target = min(pieces, Int(Double(pieces) * timer / 2.2))
            while drained < target { canvas.hide(drained); drained += 1 }
            if drained >= pieces { restart() }
        }
    }

    private func isFree(_ c: Cell) -> Bool {
        c.x >= 0 && c.y >= 0 && c.z >= 0 && c.x < size.x && c.y < size.y && c.z < size.z && !used.contains(c)
    }

    private func growPipes(_ dt: Double) {
        let full = used.count > size.x * size.y * size.z / 5
        while !full && pipes.count < settings.count {
            guard let pipe = spawn() else { break }
            pipes.append(pipe)
        }
        for i in pipes.indices {
            pipes[i].time += dt * settings.speed
            while pipes[i].time >= 1 && !pipes[i].dead {
                let extra = pipes[i].time - 1
                pipes[i].time = 1
                draw(pipes[i])
                pipes[i].time = extra
                if full { finish(&pipes[i]) } else { advance(&pipes[i]) }
            }
            if !pipes[i].dead { draw(pipes[i]) }
        }
        pipes.removeAll { $0.dead }
        if pipes.isEmpty && (full || spawnFailed) { mode = .holding; timer = 0 }
    }

    private var spawnFailed = false

    private func spawn() -> Pipe? {
        spawnFailed = false
        for _ in 0..<200 {
            let c = Cell(x: Int.random(in: 0..<size.x), y: Int.random(in: 0..<size.y), z: Int.random(in: 0..<size.z))
            guard isFree(c) else { continue }
            guard let d = Cell.directions.filter({ isFree(c + $0) }).randomElement() else { continue }
            let taken = Set(pipes.map { $0.color })
            let color = (0..<colors).filter { !taken.contains($0) }.randomElement() ?? Int.random(in: 0..<colors)
            used.insert(c)
            var pipe = Pipe(cell: c, next: d, color: color, maxLength: Int.random(in: 40...130))
            lay(&pipe, [Part(shape: .ball, start: 0, end: 0),
                        Part(shape: .tube(from: 0, to: 0.5, d), start: 0, end: 1)])
            return pipe
        }
        spawnFailed = true
        return nil
    }

    /// Enters the next cell, choosing straight or turn before anything is drawn there.
    private func advance(_ pipe: inout Pipe) {
        let cell = pipe.cell + pipe.next
        guard isFree(cell), pipe.length < pipe.maxLength else { finish(&pipe); return }
        pipe.length += 1
        pipe.cell = cell
        used.insert(cell)

        let d = pipe.next
        let turns = Cell.directions.filter { $0.isPerpendicular(to: d) && isFree(cell + $0) }
        let canGoStraight = isFree(cell + d)
        guard let turn = turns.randomElement(), !(canGoStraight && Double.random(in: 0..<1) < 0.68) else {
            lay(&pipe, [Part(shape: .tube(from: -0.5, to: 0.5, d), start: 0, end: 1)])
            return
        }
        pipe.next = turn
        let bend: Bool
        switch settings.joints {
        case .mixed: bend = Bool.random()
        case .bends: bend = true
        case .round: bend = false
        }
        let gap = bend ? Self.bendRadius : 0
        lay(&pipe, [
            Part(shape: .tube(from: -0.5, to: -gap, d), start: 0, end: 0.45),
            Part(shape: bend ? .bend(from: d, to: turn) : .ball, start: 0.45, end: 0.45),
            Part(shape: .tube(from: gap, to: 0.5, turn), start: 0.55, end: 1)
        ])
    }

    private func finish(_ pipe: inout Pipe) {
        lay(&pipe, [Part(shape: .cap(pipe.next), start: 0, end: 0)])
        draw(pipe)
        pipe.dead = true
    }

    private func lay(_ pipe: inout Pipe, _ parts: [Part]) {
        pipe.parts = parts.map { (index: canvas.add($0.shape, at: pipe.cell, color: pipe.color), part: $0) }
        pieces += parts.count
    }

    private func draw(_ pipe: Pipe) {
        for (index, part) in pipe.parts where pipe.time >= part.start {
            let span = part.end - part.start
            canvas.grow(index, to: span > 0 ? min(1, (pipe.time - part.start) / span) : 1)
        }
    }
}
