#if canImport(SwiftUI)
import SwiftUI
import DionCore

/// Renders a note's Markdown. Checklist items can be ticked when `onToggleTask` is set.
struct MarkdownView: View {
    let text: String
    var onToggleTask: ((Int) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(Markdown.blocks(text).enumerated()), id: \.offset) { _, block in
                blockView(block)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func blockView(_ block: MarkdownBlock) -> some View {
        switch block {
        case .heading(let level, let text):
            inline(text)
                .font(level == 1 ? .title2.bold() : level == 2 ? .title3.bold() : .headline)
                .padding(.top, level <= 2 ? 6 : 2)

        case .bullet(let text, let indent):
            listRow(marker: Text(indent == 0 ? "•" : "◦"), text: text, indent: indent)

        case .numbered(let number, let text, let indent):
            listRow(marker: Text("\(number).").monospacedDigit(), text: text, indent: indent)

        case .task(let isDone, let text, let indent, let line):
            Button {
                Motion.toggle(becomingDone: !isDone) { onToggleTask?(line) }
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: isDone ? "checkmark.square.fill" : "square")
                        .foregroundStyle(isDone ? Color.green : Color.secondary)
                        .checkTransition()
                    inline(text)
                        .strikethrough(isDone)
                        .foregroundStyle(isDone ? Color.secondary : Color.primary)
                }
            }
            .buttonStyle(.pressable)
            .disabled(onToggleTask == nil)
            .padding(.leading, CGFloat(indent) * 18)

        case .quote(let text):
            inline(text)
                .foregroundStyle(.secondary)
                .padding(.leading, 12)
                .overlay(alignment: .leading) {
                    Rectangle().fill(.tint).frame(width: 3)
                }

        case .code(let text):
            ScrollView(.horizontal, showsIndicators: false) {
                Text(text)
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(10)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8))

        case .rule:
            Divider()

        case .paragraph(let text):
            inline(text)
        }
    }

    private func listRow(marker: Text, text: String, indent: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            marker.foregroundStyle(.secondary)
            inline(text)
        }
        .padding(.leading, CGFloat(indent) * 18)
    }

    /// Bold, italic, `code`, ~~strike~~ and links inside a block.
    private func inline(_ text: String) -> Text {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        if let attributed = try? AttributedString(markdown: text, options: options) {
            return Text(attributed)
        }
        return Text(text)
    }
}
#endif
