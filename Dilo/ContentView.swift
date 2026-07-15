import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var viewModel = ExpressionViewModel()
    @State private var showingCopiedConfirmation = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    intro
                    inputCard
                    resultContent
                    historySection
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .background(DiloPalette.background)
            .navigationTitle("Dilo")
            .navigationBarTitleDisplayMode(.large)
            .tint(DiloPalette.accent)
            .toolbar {
                if !viewModel.input.isEmpty || viewModel.state != .idle {
                    Button("Clear", role: .destructive) { viewModel.clear() }
                        .accessibilityLabel("Clear input and result")
                }
            }
        }
        .onDisappear { viewModel.stopSpeaking() }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Say it naturally in Spanish")
                .font(.title3.weight(.semibold))
                .foregroundStyle(DiloPalette.ink)
            Text("Enter anything you want to say, in any language.")
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }

    private var inputCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Your phrase")
                .font(.headline)
                .foregroundStyle(DiloPalette.accent)

            TextEditor(text: $viewModel.input)
                .frame(minHeight: 120)
                .scrollContentBackground(.hidden)
                .padding(10)
                .background(DiloPalette.input, in: RoundedRectangle(cornerRadius: 12))
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(DiloPalette.border, lineWidth: 1)
                }
                .accessibilityLabel("Phrase to translate into Spanish")

            Button(action: viewModel.generate) {
                HStack(spacing: 8) {
                    if viewModel.state == .loading { ProgressView().tint(.white) }
                    Text(viewModel.state == .loading ? "Generating…" : "Generate Spanish")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .tint(DiloPalette.accent)
            .buttonBorderShape(.roundedRectangle(radius: 12))
            .disabled(!viewModel.canGenerate)
            .accessibilityLabel(viewModel.state == .loading ? "Generating Spanish" : "Generate Spanish")
        }
        .cardStyle()
    }

    @ViewBuilder
    private var resultContent: some View {
        switch viewModel.state {
        case .idle:
            EmptyView()
        case .loading:
            Text("Finding a natural way to say it…")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
        case .error(let message):
            Label(message, systemImage: "exclamationmark.triangle")
                .foregroundStyle(.red)
                .cardStyle()
                .accessibilityLabel("Generation failed: \(message)")
        case .success(let expression):
            resultCard(expression)
        }
    }

    private func resultCard(_ expression: SpanishExpression) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Spanish")
                .font(.headline)
                .foregroundStyle(DiloPalette.accent)

            Text(expression.primary)
                .font(.title2.weight(.semibold))
                .foregroundStyle(DiloPalette.ink)
                .textSelection(.enabled)

            HStack(spacing: 12) {
                actionButton("Play", icon: "play.fill") { viewModel.speak(expression.primary, slowly: false) }
                actionButton("Slow", icon: "tortoise.fill") { viewModel.speak(expression.primary, slowly: true) }
                actionButton(showingCopiedConfirmation ? "Copied" : "Copy", icon: "doc.on.doc") {
                    UIPasteboard.general.string = expression.primary
                    showingCopiedConfirmation = true
                    Task {
                        try? await Task.sleep(for: .seconds(1.5))
                        showingCopiedConfirmation = false
                    }
                }
            }

            Divider()
            VStack(alignment: .leading, spacing: 8) {
                Text("More casual")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(expression.casual)
                    .font(.body)
                    .textSelection(.enabled)
                if !expression.note.isEmpty {
                    Text(expression.note)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()
            VStack(alignment: .leading, spacing: 12) {
                Text("Word breakdown")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                ForEach(expression.breakdown) { item in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(item.word)
                            .font(.body.weight(.medium))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(item.meaning)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .cardStyle()
        .overlay(alignment: .topLeading) {
            Capsule()
                .fill(DiloPalette.accent)
                .frame(width: 44, height: 4)
                .padding(.leading, 18)
        }
    }

    @ViewBuilder
    private var historySection: some View {
        if !viewModel.history.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("History")
                        .font(.headline)
                        .foregroundStyle(DiloPalette.accent)
                    Spacer()
                    Button("Clear history", role: .destructive) {
                        viewModel.clearHistory()
                    }
                    .font(.footnote)
                    .accessibilityLabel("Clear all history")
                }

                ForEach(viewModel.history) { item in
                    Button {
                        viewModel.openHistoryItem(item)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(item.sourceText)
                                .font(.subheadline)
                                .foregroundStyle(DiloPalette.ink)
                                .lineLimit(1)
                            Text(item.expression.primary)
                                .font(.body.weight(.medium))
                                .foregroundStyle(DiloPalette.accent)
                                .lineLimit(1)
                            Text(item.createdAt.formatted(.dateTime.month(.abbreviated).day().hour().minute().locale(Locale(identifier: "en_US"))))
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Open history item: \(item.expression.primary)")

                    if item.id != viewModel.history.last?.id {
                        Divider()
                    }
                }
            }
            .cardStyle()
        }
    }

    private func actionButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        }
        .buttonStyle(.bordered)
        .tint(DiloPalette.accent)
        .buttonBorderShape(.roundedRectangle(radius: 10))
        .accessibilityLabel(title)
    }
}

private extension View {
    func cardStyle() -> some View {
        self
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DiloPalette.card, in: RoundedRectangle(cornerRadius: 18))
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .stroke(DiloPalette.border, lineWidth: 1)
            }
    }
}

private enum DiloPalette {
    static let accent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.82, green: 0.28, blue: 0.36, alpha: 1)
            : UIColor(red: 0.43, green: 0.07, blue: 0.12, alpha: 1)
    })

    static let background = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.055, green: 0.045, blue: 0.045, alpha: 1)
            : UIColor(red: 0.975, green: 0.965, blue: 0.955, alpha: 1)
    })

    static let card = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.105, green: 0.09, blue: 0.09, alpha: 1)
            : .white
    })

    static let input = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.14, green: 0.12, blue: 0.12, alpha: 1)
            : UIColor(red: 0.985, green: 0.98, blue: 0.975, alpha: 1)
    })

    static let ink = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? .white : UIColor(red: 0.12, green: 0.09, blue: 0.09, alpha: 1)
    })

    static let border = accent.opacity(0.14)
}

#Preview {
    ContentView()
}
