import SwiftUI

struct EngineSettingsView: View {
    @ObservedObject var settings: SettingsStore
    @ObservedObject var models: ModelDownloader

    private static let idleChoices = [30, 60, 120, 300, 600, 1_800]

    var body: some View {
        SettingsPage(title: "Engine", subtitle: Self.subtitle) {
            SettingsSection(title: "Inference") {
                SettingsRow(title: "Engine", detail: settings.engineMode.detail) {
                    MonoMenuPicker(selection: $settings.engineMode, options: EngineMode.allCases) { $0.title }
                }
            }

            SettingsSection(title: "llama.cpp models") {
                ForEach(Array(ModelCatalog.all.enumerated()), id: \.element.id) { index, model in
                    if index > 0 {
                        SettingsDivider()
                    }
                    ModelRow(model: model, state: models.state(of: model),
                             isChosen: settings.llamaModelID == model.id,
                             isRecommended: model == ModelCatalog.recommended,
                             downloadDisabled: models.isBusy,
                             choose: { settings.llamaModelID = model.id },
                             download: { models.download(model) },
                             cancel: models.cancel,
                             delete: { models.delete(model) })
                }
            }

            #if !WALDO_LITE
            SettingsSection(title: "Vision add-ons",
                            footer: "Explain uses the chosen model plus its vision add-on to read what you capture on screen.") {
                ForEach(Array(ModelCatalog.projectors.enumerated()), id: \.element.id) { index, projector in
                    if index > 0 {
                        SettingsDivider()
                    }
                    ModelRow(model: projector, state: models.state(of: projector),
                             isChosen: false,
                             isRecommended: ModelCatalog.vision(for: ModelCatalog.recommended) == projector,
                             downloadDisabled: models.isBusy,
                             choose: nil,
                             download: { models.download(projector) },
                             cancel: models.cancel,
                             delete: { models.delete(projector) })
                }
            }
            #endif

            SettingsSection(title: "Memory") {
                SettingsRow(title: "Unload after",
                            detail: "The model stays in memory for this long after its last use, so the next request starts fast.") {
                    MonoMenuPicker(selection: $settings.llamaIdleUnloadSeconds, options: Self.idleChoices, title: Self.idleTitle)
                }
            }
        }
        .onAppear(perform: models.refresh)
    }

    #if WALDO_LITE
    private static let subtitle = "The model that runs on this Mac. Your text never leaves it."
    #else
    private static let subtitle = "The model that runs on this Mac. Your text never leaves it, except the web searches you turn on in Explain."
    #endif

    private static func idleTitle(_ seconds: Int) -> String {
        seconds < 60 ? "\(seconds) seconds" : seconds == 60 ? "1 minute" : "\(seconds / 60) minutes"
    }
}

private struct ModelRow: View {
    let model: ModelInfo
    let state: ModelDownloader.State
    let isChosen: Bool
    let isRecommended: Bool
    let downloadDisabled: Bool
    /// Nil for files that aren't chosen on their own (vision add-ons).
    let choose: (() -> Void)?
    let download: () -> Void
    let cancel: () -> Void
    let delete: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if let choose {
                chooseButton(choose)
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(model.name)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.text)
                    if isRecommended {
                        Badge("Recommended", prominent: true)
                    }
                }
                SettingsCaption("\(model.summary) \(model.formattedSize).")
                status
            }
            Spacer(minLength: 12)
            actions
        }
        .padding(.vertical, 12)
    }

    private func chooseButton(_ choose: @escaping () -> Void) -> some View {
        Button(action: choose) {
            ZStack {
                Circle().fill(Theme.control)
                Circle().strokeBorder(Theme.border, lineWidth: 1)
                if isChosen {
                    Circle().fill(Theme.accentFill)
                    Circle().fill(Theme.onAccent).frame(width: 6, height: 6)
                }
            }
            .frame(width: 16, height: 16)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .padding(.top, 1)
        .accessibilityLabel(isChosen ? "Chosen" : "Choose \(model.name)")
    }

    @ViewBuilder private var status: some View {
        switch state {
        case .downloading(let fraction):
            VStack(alignment: .leading, spacing: 4) {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.divider)
                        Capsule().fill(Theme.accentFill).frame(width: proxy.size.width * fraction)
                    }
                }
                .frame(height: 4)
                Text("Downloading… \(Int(fraction * 100))%")
                    .monospacedDigit()
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.secondaryText)
            }
            .padding(.top, 4)
        case .verifying:
            Text("Verifying download…")
                .font(.system(size: 11.5))
                .foregroundStyle(Theme.secondaryText)
        case .failed(let message):
            Text(message)
                .font(.system(size: 11.5))
                .foregroundStyle(Theme.danger)
        case .installed, .notInstalled:
            EmptyView()
        }
    }

    @ViewBuilder private var actions: some View {
        switch state {
        case .downloading:
            Button("Cancel", action: cancel).buttonStyle(.monoSecondary)
        case .verifying:
            ProgressView().controlSize(.small).scaleEffect(0.8)
        case .installed:
            Button("Delete", role: .destructive, action: delete).buttonStyle(.monoDestructive)
        case .notInstalled, .failed:
            Button("Download", action: download)
                .buttonStyle(.monoPrimary)
                .disabled(downloadDisabled)
        }
    }
}
