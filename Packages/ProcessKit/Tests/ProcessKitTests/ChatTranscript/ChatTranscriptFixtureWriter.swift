import Foundation

/// Writes a big invented transcript for the perf test: blocks of typical lines (prompt, request copy, thinking, text,
/// tool calls and results, attachment, turn duration, sometimes a pasted image), each with unique ids, until the
/// file reaches the wanted size. Every text is filler.
enum ChatTranscriptFixtureWriter {
    /// A pasted image's base64 length: the median seen in real files is about 350 KB (design §1).
    static let imageBase64Characters = 350 * 1024
    /// One block in this many has a pasted image.
    static let imageEveryBlocks = 10
    private static let filler = String(repeating: "lorem ipsum dolor sit amet ", count: 40)

    static func write(_ file: URL, bytes: Int) throws {
        FileManager.default.createFile(atPath: file.path(percentEncoded: false), contents: nil)
        let handle = try FileHandle(forWritingTo: file)
        defer {
            // `try?`: closing the generated file; a failure shows when the test reads it.
            try? handle.close()
        }
        var written = 0
        var index = 0
        while written < bytes {
            let data = Data(block(index).utf8)
            try handle.write(contentsOf: data)
            written += data.count
            index += 1
        }
    }

    /// About 20 lines, as a live burst appends.
    static func liveBurst(_ index: Int) -> Data {
        Data((block(index) + block(index + 1)).utf8)
    }

    static func block(_ index: Int) -> String {
        let user = "u\(index)"
        let tool = "toolu_\(index)"
        var lines = [
            #"{"parentUuid":"z\#(index - 1)","type":"user","uuid":"\#(user)","message":{"role":"user","content":"Prompt \#(index): \#(filler.prefix(200))"}}"#,
            #"{"type":"api-request-blob","uuid":"r\#(index)","blob":"\#(String(repeating: filler, count: 8))"}"#,
            #"{"parentUuid":"\#(user)","type":"assistant","uuid":"a\#(index)","message":{"id":"m\#(index)","content":[{"type":"thinking","thinking":"\#(filler)","signature":"s"}]}}"#,
            #"{"parentUuid":"a\#(index)","type":"assistant","uuid":"b\#(index)","message":{"id":"m\#(index)","content":[{"type":"text","text":"Step \#(index)\n\n\#(filler)"}]}}"#,
            #"{"parentUuid":"b\#(index)","type":"assistant","uuid":"c\#(index)","message":{"id":"m\#(index)","content":[{"type":"tool_use","id":"\#(tool)","name":"Bash","input":{"command":"make test","description":"Run tests"}}]}}"#,
            #"{"parentUuid":"c\#(index)","type":"user","uuid":"d\#(index)","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"\#(tool)","content":"\#(String(repeating: filler + "\n", count: 3))"}]},"toolUseResult":{"stdout":"x","stderr":"","interrupted":false}}"#,
            #"{"parentUuid":"d\#(index)","type":"assistant","uuid":"e\#(index)","message":{"id":"n\#(index)","content":[{"type":"tool_use","id":"\#(tool)r","name":"Read","input":{"file_path":"/work/demo/File\#(index).swift"}}]}}"#,
            #"{"parentUuid":"e\#(index)","type":"user","uuid":"f\#(index)","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"\#(tool)r","content":"\#(String(repeating: filler + "\n", count: 6))"}]}}"#,
            #"{"parentUuid":"f\#(index)","type":"attachment","uuid":"g\#(index)","attachment":{"type":"hook_success","content":"\#(filler.prefix(400))"}}"#,
            #"{"parentUuid":"f\#(index)","type":"system","subtype":"turn_duration","uuid":"h\#(index)","durationMs":1234}"#,
            #"{"parentUuid":"f\#(index)","type":"assistant","uuid":"z\#(index)","message":{"id":"o\#(index)","content":[{"type":"text","text":"Done with \#(index)."}]}}"#,
        ]
        if index % imageEveryBlocks == 0 {
            lines.append(imageLine(index))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    private static func imageLine(_ index: Int) -> String {
        let data = ChatLines.pngBase64 + String(repeating: "A", count: imageBase64Characters)
        return #"{"parentUuid":"z\#(index)","type":"user","uuid":"i\#(index)","message":{"role":"user","content":[{"type":"text","text":"[Image #1]"},{"type":"image","source":{"type":"base64","media_type":"image/png","data":"\#(data)"}}]}}"#
    }
}
