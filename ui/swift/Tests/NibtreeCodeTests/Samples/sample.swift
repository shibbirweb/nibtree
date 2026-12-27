#!/usr/bin/swift
import Foundation
@testable import NibtreeCode

/// An order. /* Comments may hold comments. */
@MainActor @available(macOS 14, *)
public final class Order<T: Comparable>: Base, Store where T: Sendable {
    static let limit = 0x1F_FF, mask = 0b1010_0001, mode = 0o755, big = 0x1.8p-3
    private(set) var total: Double = 12.5e-3 + -5 - 1_000.25E10
    weak var delegate: (any OrderDelegate)?
    unowned(safe) let owner: AnyObject
    let `class` = "a name", größe: String? = nil

    /* A block
       /* two deep */ over lines. */
    init(name: String, count: Int = 0) throws {
        self.name = name
        super.init()
        guard let first = items.first(where: { $0.size > 0 && !$0.isDone }) else { return }
        items.sort { $0.total < $1.total }
        print("Order \(name) has \(count + (1 * 2)) items: \(items.map { "<\($0.name)>" }.joined(separator: ", "))")
    }

    func save<S: Sequence>(_ items: S, to url: URL) async throws -> [S.Element] where S.Element == T {
        for item in items {
            if case .done(let date) = item.state, date >= .now || item.isEmpty { continue }
            sizes[0] += Int(item.size) * -1 / 2 % 3
            try await store.add(item, at: \.path)
        }
        switch total {
        case 0..<10: return []
        case 10...: fallthrough
        default: throw OrderError.tooMany(count: total ?? 0)
        }
    }

    var text: String {
        get { "" }
        set {
            _ = """
                {"id": "\(id)", "path": "C:\\temp"}
                "quoted" and \"""
                日本
                """
        }
    }

    #if DEBUG
        @objc dynamic func debug() { #selector(run) }
    #endif
}

extension Array: Named where Element == Int { typealias Item = Element }
protocol Store: Actor { associatedtype Item; func add(_ item: Item) async }
actor Counter { nonisolated let id = UUID(); subscript(index: Int) -> UInt8 { 0 } }
enum Tone: String, CaseIterable { case warm, cold = "c"; indirect case both(Tone) }
infix operator **: MultiplicationPrecedence
let pattern = /a+b/, tuple = (1, "two"), same = a === b ? true : false
let value = x.0.1 + x.$name + $name + @ + ~mask ^ 1 // The end
let raw = #"a "raw" text"#
let multi = "a \(b
    + c) d"
let bad = "never ends here
let letter = 'a \
let open = "deep \(call("in
side") never
let gone = """
    never \(ends
    /* here /* or
    here */
