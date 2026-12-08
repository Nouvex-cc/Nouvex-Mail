// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import SQLite3
import Testing

struct SearchTests {
    private func fit(_ typed: String, _ word: String) -> Int {
        Search.likeness(Search.Term(Search.words(typed)[0]), Search.Term(Search.words(word)[0]))
    }

    @Test func likeness() {
        #expect(fit("kündigung", "Kuendigung") == 1)
        #expect(fit("kundigung", "Kündigung") == 4)
        #expect(fit("künd", "Kündigung") == 3)
        #expect(fit("rechnungen", "Rechnung") == 3)
        #expect(fit("rechnung", "Stromrechnung") == 2)
        #expect(fit("hartman", "Hartmann") == 3)
        #expect(fit("lnea", "Lena") == 1)
        #expect(fit("pubilc", "Public") == 1)
        #expect(fit("kys", "Keys") == 0)
    }

    @Test func words() {
        #expect(Search.words("Müller, lena@x.de — Größe\u{200B}NEU ½ Ćao 東京 a\u{308}b") == ["muller", "lena", "x", "de", "große", "neu", "½", "cao", "東京", "ab"])
    }

    // Sender, subject and preview of each mail, in the order they were sent; "trash:" puts one in the Trash.
    private func index(_ mails: [(String, String, String)]) throws -> Search.Index {
        var db: OpaquePointer?
        sqlite3_open(":memory:", &db)
        defer { sqlite3_close(db) }
        var sql = """
            CREATE TABLE mailbox (id TEXT, role TEXT);
            INSERT INTO mailbox VALUES ('in', 'inbox'), ('bin', 'trash');
            CREATE TABLE message (accountId TEXT, mailboxId TEXT, threadId TEXT, sentAt TEXT, attachments INT, spam INT, fromName TEXT, fromAddr TEXT, subject TEXT, snippet TEXT);
            """
        for (i, m) in mails.enumerated() {
            let trash = m.1.hasPrefix("trash:"), thread = m.1.hasPrefix("Re: ") ? String(m.1.dropFirst(4)) : m.1
            sql += "INSERT INTO message VALUES ('\(i % 2 == 0 ? "a" : "b")', '\(trash ? "bin" : "in")', '\(thread)', '2026-01-\(10 + i) 08:00:00.000', \(i % 3 == 0 ? 1 : 0), 0, '\(m.0)', '', '\(m.1)', '\(m.2)');"
        }
        #expect(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK)
        return try Search.Index(db!, revision: 1)
    }

    private let mails = [
        ("Stadtwerke", "Ihre Paketankündigung", "Strom"),
        ("Anna Hartmann", "Hallo", "Ihre Kündigung ist da, mit Rechnung"),
        ("Lena Public", "Stromrechnung", "Keys und Rechnungen"),
        ("Lena Public", "Re: Stromrechnung", "Danke für die Rechnung"),
        ("Bank", "trash:Kündigung", "Kündigung"),
        ("Zoë Übermut", "Größe geändert", "Kuendigung zum Monatsende"),
    ]

    @Test func theWordComesBeforeAWordItIsPartOf() throws {
        let index = try index(mails), all = Search.Index.Filter(accounts: ["a", "b"])
        // Rows count from 1: the word itself in a preview, then inside a subject, then a typo; never the Trash.
        #expect(index.find(Search.terms("kündigung"), all, limit: 9) == [[2], [1], [6]])
        #expect(index.find(Search.terms("kündigung strom"), all, limit: 9) == [[1]])
        #expect(index.find(Search.terms("kündigung"), .init(accounts: ["a"]), limit: 9) == [[1]])
        // A conversation's mails stay together, where its best one is.
        #expect(index.find(Search.terms("rechnung"), all, limit: 9) == [[4, 3], [2]])
        #expect(index.find(Search.terms("rechnung"), all, limit: 1) == [[4, 3]])
        #expect(index.find(Search.terms("rechnung"), .init(accounts: ["a", "b"], attachment: true), limit: 9) == [[4]])
        #expect(index.find(Search.terms("rechnung"), .init(accounts: ["a", "b"], before: Search.Index.stamp(Date(timeIntervalSince1970: 1_768_176_000))), limit: 9) == [[2]])
        #expect(index.find(Search.terms("rechnung"), .init(accounts: ["a", "b"], only: [2, 3]), limit: 9) == [[2], [3]])
        // Filters alone: everything, newest first.
        #expect(index.find([], all, limit: .max) == [[6], [4, 3], [2], [1]])
        #expect(index.senders(Search.terms("len pub"), limit: 9) == [4, 3])
    }

    // The index finds for a typed word exactly the mails that have a word likeness says fits.
    @Test func theIndexAgreesWithLikeness() throws {
        let index = try index(mails), all = Search.Index.Filter(accounts: ["a", "b"])
        for typed in ["ku", "kün", "kundigung", "kuendigung", "rechnungen", "rechnugn", "strom", "hartman", "lnea", "pubilc", "kys", "große", "ubermut", "zoe", "ankund", "monatsend", "xx"] {
            let term = Search.terms(typed)[0]
            let expected = mails.enumerated().filter { _, m in
                !m.1.hasPrefix("trash:") && Search.terms("\(m.0) \(m.1) \(m.2)").contains { Search.likeness(term, $0) > 0 }
            }.map { Int64($0.offset + 1) }
            #expect(Set(index.find([term], all, limit: .max).joined()) == Set(expected), "\(typed)")
        }
    }
}
