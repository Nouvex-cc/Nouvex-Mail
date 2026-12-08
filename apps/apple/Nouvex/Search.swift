// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import SQLite3

/// How typed words fit the words of a mail. The web ranks the same way, in apps/web/src/search.ts; a change here
/// belongs there too.
enum Search {
    /// A folded word as bytes, and which letters it has.
    struct Term: Sendable {
        let text: String
        let bytes: [UInt8]
        let letters: UInt32

        init(_ folded: String) {
            text = folded
            bytes = Array(folded.utf8)
            letters = bytes.reduce(0) { $0 | 1 << ($1 & 31) }
        }
    }

    // What a two-byte letter becomes: how many bytes and, above that, up to three of them; or one of these.
    private static let apart: UInt64 = 0, dropped: UInt64 = 1 << 63, unknown: UInt64 = 1 << 62
    // Folding a letter the slow way once, for every letter of two bytes: Latin with accents, Greek, Cyrillic.
    private static let fold: [UInt64] = (0..<0x800).map { point in
        guard point >= 0x80, let scalar = Unicode.Scalar(UInt32(point)) else { return apart }
        // An accent on its own, after the letter it belongs to.
        if [.nonspacingMark, .spacingMark, .enclosingMark].contains(scalar.properties.generalCategory) { return dropped }
        let folded = String(Character(scalar)).folding(options: .diacriticInsensitive, locale: nil).lowercased()
        guard !folded.isEmpty, folded.allSatisfy({ $0.isLetter || $0.isNumber }) else { return apart }
        let bytes = Array(folded.utf8)
        return bytes.count > 3 ? unknown : bytes.reversed().reduce(UInt64(0)) { $0 << 8 | UInt64($1) } << 8 | UInt64(bytes.count)
    }

    /// Hands over each word of a text, lowercase and without accents, so "muller" finds "Müller" and "lena@x" finds
    /// "lena". Only words with letters beyond two bytes take the slow folding.
    static func each(_ text: UnsafeBufferPointer<UInt8>, _ found: (UnsafeBufferPointer<UInt8>) -> Void) {
        withUnsafeTemporaryAllocation(of: UInt8.self, capacity: text.count * 2 + 1) { word in
            var n = 0, plain = true, i = 0
            func end() {
                if n == 0 { return }
                let bytes = UnsafeBufferPointer(rebasing: word[..<n])
                if plain { found(bytes) } else {
                    let folded = String(decoding: bytes, as: UTF8.self).folding(options: .diacriticInsensitive, locale: nil).lowercased()
                    for part in folded.split(whereSeparator: { !$0.isLetter && !$0.isNumber }) {
                        var part = part
                        part.withUTF8(found)
                    }
                }
                n = 0
                plain = true
            }
            while i < text.count {
                let b = text[i]
                i += 1
                switch b {
                case 97...122, 48...57:
                    word[n] = b
                    n += 1
                case 65...90:
                    word[n] = b + 32
                    n += 1
                case 0xC2...0xDF where i < text.count && text[i] & 0xC0 == 0x80:
                    var to = fold[(Int(b) & 0x1F) << 6 | Int(text[i] & 0x3F)]
                    if to == unknown {
                        (word[n], word[n + 1]) = (b, text[i])
                        n += 2
                        plain = false
                    } else if to == apart { end() } else if to != dropped {
                        for _ in 0..<(to & 0xFF) {
                            to >>= 8
                            word[n] = UInt8(to & 0xFF)
                            n += 1
                        }
                    }
                    i += 1
                // Spaces, dashes, quotes and what can't be seen (U+2000 to U+206F).
                case 0xE2 where i + 1 < text.count && (text[i] == 0x80 || (text[i] == 0x81 && text[i + 1] < 0xB0)):
                    i += 2
                    end()
                case 128...:
                    word[n] = b
                    n += 1
                    plain = false
                default: end()
                }
            }
            end()
        }
    }

    static func words(_ s: String) -> [String] {
        var out: [String] = [], s = s
        s.withUTF8 { each($0) { out.append(String(decoding: $0, as: UTF8.self)) } }
        return out
    }

    static func terms(_ s: String) -> [Term] { words(s).map(Term.init) }

    /// How well a typed word fits a word of the mail: 4 the same, 3 how it starts or the same word with an ending
    /// ("rechnungen" for "Rechnung"), 2 inside it ("rechnung" in "stromrechnung"), 1 a typo away (two in long words,
    /// also while the word is still being typed), 0 not at all. Index.fits finds the same for every word at once.
    static func likeness(_ t: Term, _ w: Term) -> Int {
        let a = t.bytes, b = w.bytes
        if a == b { return 4 }
        if b.starts(with: a) { return 3 }
        if b.count >= 5, a.count > b.count, a.count - b.count <= 3, a.starts(with: b) { return 3 }
        if a.count >= 3, b.count > a.count, b.withUnsafeBytes({ w in a.withUnsafeBytes { memmem(w.baseAddress, w.count, $0.baseAddress, $0.count) != nil } }) { return 2 }
        if a.count < 4 { return 0 }
        var rows: [Int] = []
        return a.withUnsafeBufferPointer { a in b.withUnsafeBufferPointer { b in typo(a, b, a.count < 8 ? 1 : 2, &rows) } } ? 1 : 0
    }

    /// Whether at most `allowed` letters added, dropped, changed or two swapped turn a into b, or into how b starts:
    /// a word still being typed. rows is scratch space, kept between calls so comparing tens of thousands of words
    /// allocates nothing.
    static func typo(_ a: UnsafeBufferPointer<UInt8>, _ b: UnsafeBufferPointer<UInt8>, _ allowed: Int, _ rows: inout [Int]) -> Bool {
        if b.count < a.count - allowed || b.isEmpty { return false }
        // What's beyond this many letters can't be reached anyway.
        let width = min(b.count, a.count + allowed), size = width + 1
        if rows.count < 3 * size { rows = [Int](repeating: 0, count: 3 * size) }
        return rows.withUnsafeMutableBufferPointer { r in
            var before = 0, prev = size, row = 2 * size
            for j in 0...width { r[prev + j] = j }
            for i in 1...a.count {
                r[row] = i
                var least = i
                for j in 1...width {
                    var d = min(r[prev + j] + 1, r[row + j - 1] + 1, r[prev + j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
                    if i > 1, j > 1, a[i - 1] == b[j - 2], a[i - 2] == b[j - 1] { d = min(d, r[before + j - 2] + 1) }
                    r[row + j] = d
                    least = min(least, d)
                }
                if least > allowed { return false }
                (before, prev, row) = (prev, row, before)
            }
            // The last row says how far a is from each start of b: the whole word, or as many letters as were typed.
            return (b.count <= width && r[prev + b.count] <= allowed) || (b.count > a.count && r[prev + a.count] <= allowed)
        }
    }

    /// Every word mail has, each once, numbered in the order they came up.
    private struct Words {
        /// The words one after the other, a 0 after each.
        var bytes: [UInt8] = []
        /// Where word i starts; it ends one before where the next starts.
        var start: [Int32] = [0]
        private var slots = [Int32](repeating: -1, count: 1 << 12)
        var count: Int { start.count - 1 }

        // Where the word is in the hash table, or the free slot it belongs in.
        private func slot(_ w: UnsafeBufferPointer<UInt8>) -> Int {
            var h: UInt64 = 0xcbf2_9ce4_8422_2325
            for b in w { h = (h ^ UInt64(b)) &* 0x100_0000_01b3 }
            var at = Int(truncatingIfNeeded: h ^ (h >> 29)) & (slots.count - 1)
            while slots[at] >= 0 {
                let i = Int(slots[at]), s = Int(start[i])
                if Int(start[i + 1]) - 1 - s == w.count, bytes.withUnsafeBufferPointer({ memcmp($0.baseAddress! + s, w.baseAddress, w.count) == 0 }) { break }
                at = (at + 1) & (slots.count - 1)
            }
            return at
        }

        /// The word's number, -1 when no mail has it.
        func find(_ w: UnsafeBufferPointer<UInt8>) -> Int { Int(slots[slot(w)]) }

        mutating func number(_ w: UnsafeBufferPointer<UInt8>) -> Int {
            let at = slot(w)
            if slots[at] >= 0 { return Int(slots[at]) }
            let i = count
            slots[at] = Int32(i)
            bytes.append(contentsOf: w)
            bytes.append(0)
            start.append(Int32(bytes.count))
            if count * 2 > slots.count {
                slots = [Int32](repeating: -1, count: slots.count * 4)
                for i in 0..<count {
                    let at = bytes.withUnsafeBufferPointer { slot(UnsafeBufferPointer(rebasing: $0[Int(start[i])..<Int(start[i + 1]) - 1])) }
                    slots[at] = Int32(i)
                }
            }
            return i
        }
    }

    /// Every message's words in memory: which words there are, and for each the messages and fields it's in. A search
    /// is one pass over the words and one over the places of those that fit, with no database in between, so results
    /// are there within a keystroke on a phone. Built from the database in one read and never changed after.
    // ponytail: read whole again when mail's words or folders change (Store.index), a few bytes in memory per word of a
    // mail. Past a few hundred thousand mails, put what changed into a second small index and merge now and then.
    final class Index: Sendable {
        struct Failed: Error {}

        /// What the filter chips ask of a message, next to the words.
        struct Filter: Sendable {
            var accounts: [String]
            var attachment = false
            /// Days as stamps (Index.stamp): from after on, and before before.
            var after: UInt64?, before: UInt64?
            /// Only these messages, for what the index doesn't hold: who it's from or to, unread, starred. Those
            /// change by reading mail, and the index is only read again when its words or folders change.
            var only: Set<Int64>?
        }

        /// Which state of the mail tables it was read from.
        let revision: Int64
        // Per message: its row, when it was sent, its conversation and account by number, and the bits below.
        private let rowid: [Int64], sent: [UInt64], thread: [Int32], account: [Int32], flags: [UInt8]
        // Messages from oldest to newest, and where each one is in that order.
        private let byTime: [Int32], rank: [UInt32]
        private let accounts: [String], threads: Int
        private let words: Words, letters: [UInt32]
        // Word i is in places[first[i]..<first[i + 1]], each one message << 2 | field: 0 sender, 1 subject, 2 preview.
        private let first: [Int32], places: [UInt32]

        private static let attachment: UInt8 = 1, hidden: UInt8 = 2
        // Trash, Junk and spam are never searched.
        private static let sql = """
            SELECT m.rowid, m.accountId, m.threadId, m.sentAt, m.attachments > 0,
                m.spam OR COALESCE(b.role IN ('trash', 'junk'), 0), m.fromName, m.fromAddr, m.subject, m.snippet
            FROM message m LEFT JOIN mailbox b ON b.id = m.mailboxId
            """

        /// A date the way the index orders them: the digits of its UTC time down to the millisecond.
        static func stamp(_ date: Date) -> UInt64 {
            var utc = Calendar(identifier: .gregorian)
            utc.timeZone = .gmt
            let c = utc.dateComponents([.year, .month, .day, .hour, .minute, .second, .nanosecond], from: date)
            return [c.year!, c.month!, c.day!, c.hour!, c.minute!, c.second!].reduce(UInt64(0)) { $0 * 100 + UInt64($1) } * 1000 + UInt64(c.nanosecond! / 1_000_000)
        }

        init(_ db: OpaquePointer, revision: Int64) throws {
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db, Self.sql, -1, &statement, nil) == SQLITE_OK else { throw Failed() }
            defer { sqlite3_finalize(statement) }
            var rowid: [Int64] = [], sent: [UInt64] = [], thread: [Int32] = [], account: [Int32] = [], flags: [UInt8] = []
            var accounts: [String] = [], threads: [String: Int32] = [:]
            var words = Words()
            // Each time a word is in a field, and per word the last place noted, so a word twice in a field counts once.
            var word: [Int32] = [], place: [UInt32] = [], last: [UInt32] = []
            let fields: [(Int32, UInt32)] = [(6, 0), (7, 0), (8, 1), (9, 2)]
            var step = sqlite3_step(statement)
            while step == SQLITE_ROW {
                let message = UInt32(rowid.count)
                rowid.append(sqlite3_column_int64(statement, 0))
                let id = String(cString: sqlite3_column_text(statement, 1))
                if let i = accounts.firstIndex(of: id) { account.append(Int32(i)) } else {
                    account.append(Int32(accounts.count))
                    accounts.append(id)
                }
                let conversation = String(cString: sqlite3_column_text(statement, 2))
                if let t = threads[conversation] { thread.append(t) } else {
                    thread.append(Int32(threads.count))
                    threads[conversation] = Int32(threads.count)
                }
                // "2026-11-06 10:57:12.123" as 20261106105712123.
                var when: UInt64 = 0
                for b in UnsafeBufferPointer(start: sqlite3_column_text(statement, 3), count: Int(sqlite3_column_bytes(statement, 3))) where b >= 48 && b <= 57 {
                    when = when * 10 + UInt64(b - 48)
                }
                sent.append(when)
                flags.append((sqlite3_column_int(statement, 4) != 0 ? Self.attachment : 0) | (sqlite3_column_int(statement, 5) != 0 ? Self.hidden : 0))
                for (column, field) in fields {
                    guard let text = sqlite3_column_text(statement, column) else { continue }
                    let here = message << 2 | field
                    Search.each(UnsafeBufferPointer(start: text, count: Int(sqlite3_column_bytes(statement, column)))) { w in
                        let i = words.number(w)
                        if i == last.count { last.append(.max) }
                        if last[i] != here {
                            last[i] = here
                            word.append(Int32(i))
                            place.append(here)
                        }
                    }
                }
                step = sqlite3_step(statement)
            }
            guard step == SQLITE_DONE else { throw Failed() }
            // Sorted by word, messages in the order they were read.
            var first = [Int32](repeating: 0, count: words.count + 1)
            for w in word { first[Int(w) + 1] += 1 }
            for i in 0..<words.count { first[i + 1] += first[i] }
            var places = [UInt32](repeating: 0, count: place.count), next = first
            for (w, p) in zip(word, place) {
                places[Int(next[Int(w)])] = p
                next[Int(w)] += 1
            }
            self.revision = revision
            (self.rowid, self.sent, self.thread, self.account, self.flags) = (rowid, sent, thread, account, flags)
            (self.accounts, self.threads) = (accounts, threads.count)
            byTime = (0..<Int32(rowid.count)).sorted { sent[Int($0)] < sent[Int($1)] }
            var rank = [UInt32](repeating: 0, count: rowid.count)
            for (r, d) in byTime.enumerated() { rank[Int(d)] = UInt32(r) }
            self.rank = rank
            letters = (0..<words.count).map { i in words.bytes[Int(words.start[i])..<Int(words.start[i + 1]) - 1].reduce(0) { $0 | 1 << ($1 & 31) } }
            (self.words, self.first, self.places) = (words, first, places)
        }

        /// How well the typed word fits each word there is, the way likeness says, 0 for most.
        private func fits(_ t: Term) -> [UInt8] {
            var like = [UInt8](repeating: 0, count: words.count)
            let n = t.bytes.count, allowed = n < 4 ? 0 : n < 8 ? 1 : 2
            var rows: [Int] = []
            words.bytes.withUnsafeBufferPointer { all in
                t.bytes.withUnsafeBufferPointer { a in
                    words.start.withUnsafeBufferPointer { start in
                        letters.withUnsafeBufferPointer { letters in
                            for i in 0..<words.count {
                                // Every letter a word lacks is one that was mistyped: most words end here.
                                let missing = (t.letters & ~letters[i]).nonzeroBitCount
                                if missing > allowed { continue }
                                let at = Int(start[i]), length = Int(start[i + 1]) - 1 - at
                                let b = UnsafeBufferPointer(rebasing: all[at..<at + length])
                                if missing == 0, length >= n {
                                    if memcmp(b.baseAddress, a.baseAddress, n) == 0 {
                                        like[i] = length == n ? 4 : 3
                                        continue
                                    }
                                    if n >= 3, memmem(b.baseAddress, length, a.baseAddress, n) != nil {
                                        like[i] = 2
                                        continue
                                    }
                                }
                                // A typo away, also while the word is still being typed.
                                if allowed > 0, Search.typo(a, b, allowed, &rows) { like[i] = 1 }
                            }
                        }
                    }
                    // The same word with an ending typed after it, whatever letters the ending has.
                    for cut in 1...3 where n - cut >= 5 {
                        let i = words.find(UnsafeBufferPointer(rebasing: a[..<(n - cut)]))
                        if i >= 0 { like[i] = 3 }
                    }
                }
            }
            return like
        }

        /// The newest messages whose sender has every typed word, as it starts or inside it: for offering people.
        func senders(_ typed: [Term], limit: Int) -> [Int64] {
            var has = [Int32](repeating: 0, count: rowid.count)
            for (n, t) in typed.enumerated() {
                let like = fits(t)
                for i in 0..<words.count where like[i] >= 2 {
                    for p in places[Int(first[i])..<Int(first[i + 1])] where p & 3 == 0 && has[Int(p >> 2)] == n { has[Int(p >> 2)] = Int32(n + 1) }
                }
            }
            return typed.isEmpty ? [] : byTime.reversed().lazy.filter { has[Int($0)] == typed.count }.prefix(limit).map { self.rowid[Int($0)] }
        }

        // The word itself beats a word it's only part of, and that beats a typo, wherever in the mail each one is: a
        // Kündigung in the preview comes before a Paketankündigung in the subject. Within a tier a word in the sender
        // counts most, then the subject, then the preview.
        private static let tier: [Int32] = [0, 0, 1, 2, 2]

        /// The messages that have every typed word and pass the filter, as rows of the message table: a conversation
        /// each, best fit first, then newest. At most `limit` conversations and so many messages.
        func find(_ typed: [Term], _ filter: Filter, limit: Int, messages: Int = 2000) -> [[Int64]] {
            var score: [Int32]?
            for t in typed {
                var best = [Int32](repeating: 0, count: rowid.count)
                let like = fits(t)
                best.withUnsafeMutableBufferPointer { best in
                    for i in 0..<words.count where like[i] > 0 {
                        let l = Int32(like[i]), tier = Self.tier[Int(l)] * 1000
                        for p in places[Int(first[i])..<Int(first[i + 1])] {
                            let value = tier + l * Int32(3 - (p & 3))
                            if value > best[Int(p >> 2)] { best[Int(p >> 2)] = value }
                        }
                    }
                    // Every typed word has to be there.
                    if let score { for d in 0..<best.count { best[d] = best[d] > 0 && score[d] > 0 ? best[d] + score[d] : 0 } }
                }
                score = best
            }
            let inView = accounts.map(filter.accounts.contains)
            let asked = Self.hidden | (filter.attachment ? Self.attachment : 0), wanted = filter.attachment ? Self.attachment : 0
            // How well it fits above how new it is, so sorting numbers puts the best fit first, then the newest.
            var found: [UInt64] = []
            for d in 0..<rowid.count {
                let fit = score?[d] ?? 1
                guard fit > 0, flags[d] & asked == wanted, inView[Int(account[d])] else { continue }
                if let after = filter.after, sent[d] < after { continue }
                if let before = filter.before, sent[d] >= before { continue }
                if let only = filter.only, !only.contains(rowid[d]) { continue }
                found.append(UInt64(fit) << 32 | UInt64(rank[d]))
            }
            found.sort(by: >)
            // A conversation comes where its best message does; its other messages that fit follow it there.
            var slot = [Int32](repeating: -1, count: threads), out: [[Int64]] = [], taken = 0
            for f in found {
                let d = Int(byTime[Int(f & 0xFFFF_FFFF)]), t = Int(thread[d])
                if slot[t] < 0 {
                    if out.count == limit { continue }
                    slot[t] = Int32(out.count)
                    out.append([])
                }
                out[Int(slot[t])].append(rowid[d])
                taken += 1
                if taken == messages { break }
            }
            return out
        }
    }
}
