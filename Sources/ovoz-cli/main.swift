import Foundation
import OvozCore

var args = CommandLine.arguments
let live = args.contains("--live")
args.removeAll { $0 == "--live" }
guard args.count >= 4, let language = Language.all.first(where: { $0.id == args[2] }) else {
    print("Usage: ovoz-cli [--live] <models-dir> <\(Language.all.map(\.id).joined(separator: "|"))> <audio file>...")
    exit(2)
}
do {
    let recognizer = try Recognizer(modelsDirectory: URL(fileURLWithPath: args[1]), model: language.model)
    for path in args[3...] {
        let samples = try readSamples(URL(fileURLWithPath: path))
        let start = Date()
        let text: String
        if live {
            let session = LiveSession(recognizer: recognizer, language: language)
            var screen = LiveText(), deleted = 0
            for i in stride(from: 0, to: samples.count, by: 700) {
                guard let next = try session.push(Array(samples[i..<min(i + 700, samples.count)])) else { continue }
                deleted += screen.update(to: next)?.deleteCount ?? 0
            }
            text = try session.finish()
            deleted += screen.update(to: text, isFinal: true)?.deleteCount ?? 0
            FileHandle.standardError.write(Data("typed \(text.count) characters, \(deleted) corrected\n".utf8))
        } else {
            text = try recognizer.transcribe(samples, language: language)
        }
        let seconds = Double(samples.count) / Recognizer.sampleRate
        print(String(format: "%@\t%.1f\t%.2f\t%@", (path as NSString).lastPathComponent, seconds, -start.timeIntervalSinceNow, text))
    }
} catch {
    FileHandle.standardError.write(Data("error: \(error.localizedDescription)\n".utf8))
    exit(1)
}
