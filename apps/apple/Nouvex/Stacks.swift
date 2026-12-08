// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Conversations one sender started in a short time stack into one row, the same way as packages/sdk/src/stacks.ts;
/// both are checked against packages/sdk/src/stacks.fixture.json.
enum Stacks {
    /// Mail from one sender that keeps coming at most this long after the one before stacks...
    static let gap: TimeInterval = 3 * 60 * 60
    /// ...as long as the stack doesn't cover more than this.
    static let span: TimeInterval = 7 * 60 * 60

    /// Rows newest first in and out. Each group takes the place of its newest row and lists its members newest first;
    /// a group of two or more is a stack. Starred rows and rows without a sender never stack.
    static func group<T>(_ rows: [T], _ of: (T) -> (from: String, at: Date, starred: Bool)) -> [[T]] {
        var out: [[T]] = []
        // Where in `out` each sender's open stack is, with when its newest and its oldest member came.
        var open: [String: (index: Int, first: Date, last: Date)] = [:]
        for row in rows {
            let (from, at, starred) = of(row)
            let sender = from.trimmingCharacters(in: .whitespaces).lowercased()
            let stacks = !sender.isEmpty && !starred
            if stacks, let o = open[sender], o.last.timeIntervalSince(at) <= gap, o.first.timeIntervalSince(at) <= span {
                out[o.index].append(row)
                open[sender]?.last = at
                continue
            }
            out.append([row])
            if stacks { open[sender] = (out.count - 1, at, at) }
        }
        return out
    }
}
