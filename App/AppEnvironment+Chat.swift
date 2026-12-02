import CoreKit
import FileSystemKit
import Foundation
import os
import ProcessKit

/// The Chat view's services (CHATVIEW): a new transcript reader per open view, the shared Claude session locator
/// (under tests and renders the one that looks nowhere, `NoClaudeSessionLocator`), ImageIO decoders and a file check.
extension AppEnvironment {
    static func chatViews(
        locator: any ClaudeSessionLocating, readerLogger: Logger, logger: Logger
    ) -> ChatViewModelFactory {
        ChatViewModelFactory(services: ChatServices(
            makeReader: { ClaudeChatTranscriptTail(logger: readerLogger) },
            locator: locator,
            imageData: ImageIOImageDataDecoder(),
            imageFiles: ImageIOImageFileLoader(),
            isFile: { url in
                // `try?`: a path whose status cannot be read is not a file to link.
                (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
            },
            pasteboard: GeneralPasteboardWriter(),
            logger: logger
        ))
    }
}
