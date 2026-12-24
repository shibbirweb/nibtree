import Foundation
import Testing

@testable import NibtreeKit

@Suite("Core client", .timeLimit(.minutes(1)))
struct CoreClientTests {
    @Test("sends a command with its arguments and window, and reads the reply")
    func reply() async throws {
        let (client, core) = try FakeCore.client()
        let refs = Task { try await client.getRefs(repoPath: "/wörk/日本") }
        let call = try #require(await core.nextCall())
        #expect(call.command == "get_refs")
        #expect(call.windowLabel == "main")
        #expect(String(decoding: call.arguments, as: UTF8.self) == #"{"repoPath":"/wörk/日本"}"#)
        #expect(call.raw.isEmpty)

        core.answer(call, #"{"local":[],"remote":[],"tags":["v1"],"remotes":[],"later":1}"#)
        let expected = Refs(local: [], remote: [], tags: ["v1"], remotes: [])
        #expect(try await refs.value == expected)
    }

    @Test("throws the core's error, with a kind it does not know kept as it is")
    func errors() async throws {
        let (client, core) = try FakeCore.client()
        for kind in ["git", "io", "command", "invalid", "brand-new"] {
            let refs = Task { try await client.getRefs(repoPath: "/repo") }
            let call = try #require(await core.nextCall())
            core.fail(call, #"{"kind":"\#(kind)","message":"No such é"}"#)
            let error = await #expect(throws: CoreError.self) { try await refs.value }
            #expect(error?.kind.word == kind)
            #expect(error?.message == "No such é")
            #expect(error?.kind == CoreError.Kind(word: kind))
        }
    }

    @Test("says which command gave a reply it cannot read")
    func badReplies() async throws {
        let (client, core) = try FakeCore.client()
        let refs = Task { try await client.getRefs(repoPath: "/repo") }
        let call = try #require(await core.nextCall())
        core.answer(call, "[]")
        let error = await #expect(throws: CoreError.self) { try await refs.value }
        #expect(error?.kind == .unknown("badReply"))
        #expect(error?.message.contains("get_refs") == true)
    }

    @Test("gives two calls at once their own replies, in any order")
    func twoCalls() async throws {
        let (client, core) = try FakeCore.client()
        let first: Task<String, any Error> = Task { try await client.call("first") }
        let second: Task<String, any Error> = Task { try await client.call("second") }
        let calls = [await core.nextCall(), await core.nextCall()].compactMap { $0 }
        #expect(Set(calls.map(\.callId)).count == 2)
        for call in calls.reversed() {
            core.answer(call, "\"to \(call.command)\"")
        }
        #expect(try await first.value == "to first")
        #expect(try await second.value == "to second")
    }

    @Test("ignores a second reply and one nobody asked for")
    func extraReplies() async throws {
        let (client, core) = try FakeCore.client()
        let done: Task<Void, any Error> = Task { try await client.call("done") }
        let call = try #require(await core.nextCall())
        core.answer(call, "null")
        core.answer(call, "null")
        core.fail(call, "{}")
        try await done.value
    }

    @Test("delivers an event to the windows it is for, in order")
    func events() async throws {
        let (client, core) = try FakeCore.client()
        let main = client.events(for: "main")
        let other = client.events(for: "other")
        core.send("everyone", to: .all)
        core.send("only-main", to: .window("main"))
        core.send("only-other", to: .window("other"))
        core.send("not-main", to: .allBut("main"))
        core.send("nobody", to: .window("third"))
        client.releaseWindow("main")
        core.send("after", to: .all)
        client.releaseWindow("other")
        #expect(await collect(main).map(\.name) == ["everyone", "only-main"])
        #expect(await collect(other).map(\.name) == ["everyone", "only-other", "not-main", "after"])
        #expect(core.released == ["main", "other"])
    }

    @Test("keeps a stream's messages in order and ends it with the reply")
    func streams() async throws {
        let (client, core) = try FakeCore.client()
        defer { withExtendedLifetime(client) {} }
        let search: CoreStream<Int> = client.stream("search", ["query": "é"], channel: "results")
        let call = try #require(await core.nextCall())
        let arguments = try CoreJSON.decode(JSONValue.self, from: call.arguments)
        #expect(arguments == .object(["query": .string("é"), "results": .string("__CHANNEL__:1")]))
        let sent = (0..<500).map { CoreMessage.json(Data("\($0)".utf8)) }
        for message in sent {
            core.send(message, channelId: 1)
        }
        core.send(.raw(Data([0, 255])), channelId: 1)
        core.send(.json(Data("another stream's".utf8)), channelId: 2)
        core.answer(call, "42")
        #expect(await collect(search.messages) == sent + [.raw(Data([0, 255]))])
        #expect(try await search.reply.value == 42)
    }

    @Test("keeps a terminal's stream open after its reply, and ends one whose command failed")
    func openStreams() async throws {
        let (client, core) = try FakeCore.client()
        let terminal: CoreStream<Int> = client.stream("spawn", [:], channel: "output", staysOpen: true)
        let call = try #require(await core.nextCall())
        core.answer(call, "1")
        #expect(try await terminal.reply.value == 1)
        core.send(.raw(Data("late".utf8)), channelId: 1)
        #expect(client.shutdown() == 7)
        #expect(await collect(terminal.messages) == [.raw(Data("late".utf8))])

        let (nextClient, nextCore) = try FakeCore.client()
        defer { withExtendedLifetime(nextClient) {} }
        let failed: CoreStream<Int> = nextClient.stream("spawn", [:], channel: "output", staysOpen: true)
        let failedCall = try #require(await nextCore.nextCall())
        nextCore.fail(failedCall, #"{"kind":"io","message":"No shell"}"#)
        #expect(await collect(failed.messages).isEmpty)
        await #expect(throws: CoreError(kind: .io, message: "No shell")) { try await failed.reply.value }
    }

    @Test("throws at once when its task is cancelled, and drops the late reply")
    func cancelling() async throws {
        let (client, core) = try FakeCore.client()
        let refs = Task { try await client.getRefs(repoPath: "/repo") }
        let call = try #require(await core.nextCall())
        refs.cancel()
        await #expect(throws: CancellationError.self) { try await refs.value }
        core.answer(call, "null")
    }

    @Test("ends open calls and streams at shutdown, and refuses later calls")
    func shutdown() async throws {
        let (client, core) = try FakeCore.client()
        let events = client.events(for: "main")
        let refs = Task { try await client.getRefs(repoPath: "/repo") }
        let call = try #require(await core.nextCall())
        #expect(client.shutdown() == 7)
        await #expect(throws: CoreError.closed) { try await refs.value }
        core.answer(call, "null")
        #expect(await collect(events).isEmpty)
        #expect(await collect(client.events(for: "main")).isEmpty)
        await #expect(throws: CoreError.closed) { try await client.getRefs(repoPath: "/repo") }
    }

    @Test("ends streams with calls open when the client goes away")
    func goesAway() async throws {
        let core = FakeCore()
        var client: CoreClient? = CoreClient(transport: core)
        try client?.start()
        let listening = client?.events(for: "main")
        let searching: CoreStream<Int>? = client?.stream("search", [:], channel: "results")
        let events = try #require(listening)
        let search = try #require(searching)
        _ = try #require(await core.nextCall())
        client = nil
        #expect(await collect(events).isEmpty)
        #expect(await collect(search.messages).isEmpty)
        await #expect(throws: CoreError.closed) { try await search.reply.value }
    }

    @Test("starts only once")
    func startsOnce() throws {
        let (client, _) = try FakeCore.client()
        #expect(throws: CoreError.notStarted) { try client.start() }
    }
}
