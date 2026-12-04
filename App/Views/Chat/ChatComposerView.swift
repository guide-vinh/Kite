import SwiftUI

/// The composer at the bottom of the Chat view (CHATSEND): the "waiting for a choice" notice when Claude Code asks
/// something in the terminal, the message field with its placeholder, Stop while Claude works, Send, and under the
/// field "Sending…" or why a message did not go out. Views hold no logic: the rules are `ChatComposerRules`.
struct ChatComposerView: View {
    let composer: ChatComposerViewModel
    let chat: ChatViewModel
    /// The waiting notice's Show Terminal: the terminal shows and takes the keyboard.
    let showTerminal: () -> Void

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale
    @State private var textHeight: CGFloat?

    var body: some View {
        let activity = chat.composerActivity
        let rules = composer.rules(for: activity)
        VStack(spacing: 0) {
            if rules.showsWaitingNotice {
                ChatWaitingNotice(showTerminal: showTerminal)
            }
            Rectangle()
                .fill(palette.separator)
                .frame(height: Layout.chatHairline)
            VStack(alignment: .leading, spacing: scale.length(Layout.chatComposerSpacing)) {
                if !composer.attachments.isEmpty {
                    ChatComposerAttachmentsView(attachments: composer.attachments) { id in
                        composer.removeAttachment(id: id)
                    }
                }
                HStack(alignment: .bottom, spacing: scale.length(Layout.chatComposerSpacing)) {
                    field(activity: activity)
                    if rules.showsStop {
                        stopButton
                    }
                    sendButton(enabled: rules.canSend, activity: activity)
                }
                status
            }
            .padding(.horizontal, scale.length(Layout.chatHorizontalPadding))
            .padding(.vertical, scale.length(Layout.chatComposerVerticalPadding))
        }
        .background(palette.contentBackground)
    }

    private func field(activity: ChatComposerRules.Activity) -> some View {
        ZStack(alignment: .topLeading) {
            if composer.draft.isEmpty {
                Text(verbatim: ChatComposerText.placeholder(bundle: bundle, locale: locale))
                    .uiFont(Typography.chatBody)
                    .foregroundStyle(palette.secondaryLabel)
                    .lineLimit(1)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            ChatComposerEditor(
                composer: composer, draft: composer.draft, focusRequest: composer.focusRequest,
                theme: palette.theme,
                onAction: { perform($0, activity: activity) },
                onHeight: { textHeight = $0 }
            )
            .frame(height: textHeight ?? scale.textSize(Typography.chatBody.size) * Layout.chatComposerFirstLineFactor)
        }
        .padding(.horizontal, scale.length(Layout.chatComposerFieldHorizontalPadding))
        .padding(.vertical, scale.length(Layout.chatComposerFieldVerticalPadding))
        .background(palette.cardBackground, in: RoundedRectangle(cornerRadius: Layout.chatComposerCornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Layout.chatComposerCornerRadius)
                .strokeBorder(palette.separator, lineWidth: Layout.chatHairline)
        }
    }

    private var stopButton: some View {
        Button {
            composer.stop()
        } label: {
            Image(systemName: SymbolName.chatComposerStop)
                .resizable()
                .scaledToFit()
                .frame(width: buttonSide, height: buttonSide)
                .foregroundStyle(palette.secondaryLabel)
        }
        .buttonStyle(.plain)
        .help(ChatComposerText.stopHelp(bundle: bundle, locale: locale))
        .accessibilityLabel(ChatComposerText.stop(bundle: bundle, locale: locale))
    }

    private func sendButton(enabled: Bool, activity: ChatComposerRules.Activity) -> some View {
        Button {
            composer.send(activity: activity, lastPromptID: chat.lastUserPromptID)
        } label: {
            Image(systemName: SymbolName.chatComposerSend)
                .resizable()
                .scaledToFit()
                .frame(width: buttonSide, height: buttonSide)
                .foregroundStyle(enabled ? palette.accent : palette.disabledLabel)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .help(ChatComposerText.sendHelp(bundle: bundle, locale: locale))
        .accessibilityLabel(ChatComposerText.send(bundle: bundle, locale: locale))
    }

    @ViewBuilder private var status: some View {
        if let error = composer.error {
            HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.chatFooterSpacing)) {
                Image(systemName: SymbolName.chatComposerError)
                    .foregroundStyle(palette.systemRed)
                    .accessibilityHidden(true)
                Text(verbatim: error.message(bundle: bundle, locale: locale))
                    .foregroundStyle(palette.label)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button {
                    composer.dismissError()
                } label: {
                    Image(systemName: SymbolName.chatComposerDismiss)
                }
                .buttonStyle(.plain)
                .foregroundStyle(palette.secondaryLabel)
                .help(ChatComposerText.dismissError(bundle: bundle, locale: locale))
                .accessibilityLabel(ChatComposerText.dismissError(bundle: bundle, locale: locale))
            }
            .uiFont(Typography.chatSecondary)
        } else if composer.isSending(lastPromptID: chat.lastUserPromptID) {
            Text(verbatim: ChatComposerText.sending(bundle: bundle, locale: locale))
                .uiFont(Typography.chatSecondary)
                .foregroundStyle(palette.secondaryLabel)
        }
    }

    private func perform(_ action: ChatComposerKeyAction, activity: ChatComposerRules.Activity) {
        switch action {
        case .send:
            composer.send(activity: activity, lastPromptID: chat.lastUserPromptID)
        case .stop:
            if composer.rules(for: activity).showsStop {
                composer.stop()
            }
        case .newline, .ignore, .passThrough:
            break
        }
    }

    private var buttonSide: CGFloat {
        scale.length(Layout.chatComposerButtonSide)
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }
}
