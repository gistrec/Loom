import LoomCore

extension Codegen {
    func moveBindingsIntoBranches(_ starts: [Int], firstLocal: Int32, result: Int, _ code: inout [Instr]) {
        guard Self.fork(in: result..<code.count, code) != nil else { return }
        var result = result, end = result
        var readByBindings: UInt64 = 0
        for index in starts.indices.reversed() {
            let value = starts[index]..<end
            end = value.lowerBound
            let local = UInt64(1) << UInt64(Int(firstLocal) + index)
            if readByBindings & local == 0, let branch = onlyBranch(of: result..<code.count, reading: local, code) {
                Self.move(value, to: branch, &code)
                result -= value.count
            } else {
                readByBindings |= localsRead(by: code[value])
            }
        }
    }

    private func onlyBranch(of result: Range<Int>, reading local: UInt64, _ code: [Instr]) -> Int? {
        var region = result
        while let fork = Self.fork(in: region, code), localsRead(by: code[region.lowerBound..<fork.test]) & local == 0 {
            let taken = localsRead(by: code[fork.taken]) & local != 0
            guard taken != (localsRead(by: code[fork.other]) & local != 0) else { break }
            region = taken ? fork.taken : fork.other
        }
        return region == result ? nil : region.lowerBound
    }

    private static func fork(in region: Range<Int>, _ code: [Instr]) -> (test: Int, taken: Range<Int>, other: Range<Int>)? {
        for test in region {
            switch code[test] {
            case let .jumpIfFalse(target):
                let other = Int(target)
                guard case let .jump(end) = code[other - 1], Int(end) == region.upperBound else { continue }
                return (test, (test + 1)..<(other - 1), other..<region.upperBound)
            case let .shortCircuit(_, end) where Int(end) == region.upperBound:
                return (test, (test + 1)..<region.upperBound, region.upperBound..<region.upperBound)
            default:
                continue
            }
        }
        return nil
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

    private static func move(_ value: Range<Int>, to branch: Int, _ code: inout [Instr]) {
        let moved = code[value].map { $0.movingJumps(by: Int32(branch - value.upperBound)) }
        for index in value.upperBound..<branch { code[index - value.count] = code[index].movingJumps(by: Int32(-value.count), through: Int32(branch)) }
        code.replaceSubrange((branch - value.count)..<branch, with: moved)
    }
}
