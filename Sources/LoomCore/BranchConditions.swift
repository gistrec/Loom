extension LoomRuntime {
    package func branchConditions(of e: Element, in row: Element) -> [(expr: Expr, holds: Bool)] {
        let nodes = document.nodes
        let item = Int32(row.locals.count - 2)
        var conditions: [(expr: Expr, holds: Bool)] = []
        var next = e.parent
        while let parent = next, parent !== row {
            if parent.kind == .conditional, case let .expr(x) = nodes[Int(parent.node)].prop(.condition) {
                let condition = document.exprs[Int(x)]
                if readsOnly(item, condition) { conditions.append((condition, parent.key == .bool(true))) }
            }
            next = parent.parent
        }
        guard !conditions.isEmpty, countTexts(like: nodes[Int(e.node)], in: row.node, of: nodes) == 1 else { return [] }
        return conditions
    }

    private func readsOnly(_ item: Int32, _ expr: Expr) -> Bool {
        expr.code.allSatisfy {
            switch $0 {
            case .slot, .call, .host, .apply, .each: false
            case let .local(local): local == item
            default: true
            }
        }
    }

    private func countTexts(like text: Node, in index: Int32, of nodes: [Node]) -> Int {
        let node = nodes[Int(index)]
        let own = node.kind == .text && [.text, .spans, .font, .fontSize, .fontWeight].allSatisfy { node.prop($0) == text.prop($0) } ? 1 : 0
        return node.children.reduce(own) { $0 + countTexts(like: text, in: $1, of: nodes) }
    }
}
