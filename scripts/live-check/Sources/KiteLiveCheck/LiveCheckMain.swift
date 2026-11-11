import Foundation
import LiveCheckCore

/// Entry point of `kite-live-check` (see `HelpText.usage`).
@main
enum LiveCheckMain {
    @MainActor
    static func main() async {
        let console = Console()
        let catalog = CheckCatalog()
        let status: RunExitStatus
        do {
            let command = try CommandLineParser(catalog: catalog).parse(Array(CommandLine.arguments.dropFirst()))
            status = await Dispatcher(command: command, console: console, catalog: catalog).execute()
        } catch {
            console.error("kite-live-check: \(error.localizedDescription)")
            console.error("run `kite-live-check --help` for usage")
            status = .setupError
        }
        exit(status.rawValue)
    }
}
