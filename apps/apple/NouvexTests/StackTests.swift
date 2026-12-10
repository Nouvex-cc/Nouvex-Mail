// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing

/// The same cases as packages/sdk/src/stacks.test.ts, so every client stacks the same mail.
struct StackTests {
    struct Case: Decodable {
        struct Row: Decodable {
            let id: String
            let from: String
            let at: Date
            var starred: Bool?
        }

        let name: String
        let rows: [Row]
        let want: [[String]]
    }

    static let cases: [Case] = {
        let url = URL(filePath: #filePath).appending(path: "../../../../packages/sdk/src/stacks.fixture.json").standardized
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try! decoder.decode([Case].self, from: Data(contentsOf: url))
    }()

    @Test(arguments: cases.map(\.name)) func stacksLikeTheWeb(_ name: String) {
        let c = Self.cases.first { $0.name == name }!
        let got = Stacks.group(c.rows) { ($0.from, $0.at, $0.starred ?? false) }.map { $0.map(\.id) }
        #expect(got == c.want)
    }
}
