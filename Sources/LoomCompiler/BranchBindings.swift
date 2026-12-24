import LoomCore

private struct BranchRegion {
    let start: Int
    var reads: UInt64
    var allReads: UInt64
    var branches: [Int] = []
    var bindings: [Int] = []
}

extension Codegen {
    func moveBindingsIntoBranches(_ starts: [Int], firstLocal: Int32, result: Int, _ code: inout [Instr]) {
        guard Self.fork(in: result..<code.count, code) != nil else { return }
        var regions: [BranchRegion] = []
        divide(result..<code.count, code, into: &regions)
        var kept: [Int] = []
        var readByKept: UInt64 = 0
        for index in starts.indices.reversed() {
            let local = UInt64(1) << UInt64(Int(firstLocal) + index)
            let reads = localsRead(by: code[starts[index]..<(index + 1 < starts.count ? starts[index + 1] : result)])
            let path = readByKept & local == 0 ? Self.branches(reading: local, regions) : [0]
            if path.count > 1, let region = path.last {
                regions[region].bindings.append(index)
                regions[region].reads |= reads
                for region in path { regions[region].allReads |= reads }
            } else {
                kept.append(index)
                readByKept |= reads
            }
        }
        guard kept.count < starts.count else { return }
        Self.rearrange(starts + [result], kept: kept, regions, &code)
    }

    @discardableResult
    private func divide(_ range: Range<Int>, _ code: [Instr], into regions: inout [BranchRegion]) -> UInt64 {
        let fork = Self.fork(in: range, code)
        let index = regions.count
        let reads = localsRead(by: code[range.lowerBound..<(fork?.test ?? range.upperBound)])
        regions.append(BranchRegion(start: range.lowerBound, reads: reads, allReads: reads))
        for branch in fork?.branches ?? [] {
            regions[index].branches.append(regions.count)
            regions[index].allReads |= divide(branch, code, into: &regions)
        }
        return regions[index].allReads
    }

    private static func fork(in range: Range<Int>, _ code: [Instr]) -> (test: Int, branches: [Range<Int>])? {
        for test in range {
            switch code[test] {
            case let .jumpIfFalse(target):
                let other = Int(target)
                guard case let .jump(end) = code[other - 1], Int(end) == range.upperBound else { continue }
                return (test, [(test + 1)..<(other - 1), other..<range.upperBound])
            case let .shortCircuit(_, end) where Int(end) == range.upperBound:
                return (test, [(test + 1)..<range.upperBound])
            default:
                continue
            }
        }
        return nil
    }

    private static func branches(reading local: UInt64, _ regions: [BranchRegion]) -> [Int] {
        var path = [0], region = 0
        while regions[region].reads & local == 0 {
            let readers = regions[region].branches.filter { regions[$0].allReads & local != 0 }
            guard readers.count == 1 else { break }
            region = readers[0]
            path.append(region)
        }
        return path
    }

    private func localsRead(by code: ArraySlice<Instr>) -> UInt64 {
        var locals: UInt64 = 0
        for instruction in code {
            switch instruction {
            case let .local(local) where local < 64: locals |= 1 << UInt64(local)
            case let .each(_, body, base): locals |= localsRead(by: exprs[Int(body)].code[...]) & ((1 << UInt64(base)) &- 1)
            default: continue
            }
        }
        return locals
    }

    private static func rearrange(_ starts: [Int], kept: [Int], _ regions: [BranchRegion], _ code: inout [Instr]) {
        var moved = Array(code[..<starts[0]])
        moved.reserveCapacity(code.count)
        var positions = [Int32](repeating: 0, count: code.count + 1)
        func copy(_ range: Range<Int>) {
            for index in range {
                positions[index] = Int32(moved.count)
                moved.append(code[index])
            }
        }
        for binding in kept.reversed() { copy(starts[binding]..<starts[binding + 1]) }
        var copied = starts[starts.count - 1]
        for region in regions where !region.bindings.isEmpty {
            copy(copied..<region.start)
            let start = Int32(moved.count)
            for binding in region.bindings.reversed() { copy(starts[binding]..<starts[binding + 1]) }
            copy(region.start..<(region.start + 1))
            positions[region.start] = start
            copied = region.start + 1
        }
        copy(copied..<code.count)
        positions[code.count] = Int32(moved.count)
        for index in starts[0]..<moved.count {
            switch moved[index] {
            case let .jump(target): moved[index] = .jump(positions[Int(target)])
            case let .jumpIfFalse(target): moved[index] = .jumpIfFalse(positions[Int(target)])
            case let .shortCircuit(op, target): moved[index] = .shortCircuit(op, positions[Int(target)])
            default: continue
            }
        }
        code = moved
    }
}
