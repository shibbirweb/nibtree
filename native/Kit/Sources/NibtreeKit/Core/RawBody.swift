import Foundation

/// The body of a command that takes a large text, as `src/lib/rawBody.ts` makes it: the arguments as one line of JSON,
/// then the text as UTF-8, which saves the escaping and parsing a JSON string needs.
enum RawBody {
    static func data(_ arguments: CoreArguments, text: String) throws -> Data {
        var body = try CoreJSON.encode(arguments)
        body.append(UInt8(ascii: "\n"))
        body.append(Data(text.utf8))
        return body
    }
}
