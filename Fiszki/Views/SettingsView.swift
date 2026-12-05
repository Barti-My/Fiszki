import SwiftUI
import SwiftData
import UIKit
import UniformTypeIdentifiers
import UserNotifications

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL

    @AppStorage(ReminderSettings.enabledKey) private var reminderEnabled = false
    @AppStorage(ReminderSettings.minutesKey) private var reminderMinutes = ReminderSettings.defaultMinutes

    @State private var notificationsDenied = false
    @State private var copied = false
    @State private var exporting = false
    @State private var alert: AppAlert?

    var body: some View {
        NavigationStack {
            Form {
                reminderSection
                sampleSection
            }
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle("Ustawienia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Gotowe") { dismiss() }
                        .fontWeight(.semibold)
                        .accessibilityIdentifier("settingsDoneButton")
                }
            }
            .fileExporter(
                isPresented: $exporting,
                document: SampleJSONDocument(),
                contentType: .json,
                defaultFilename: SampleJSONDocument.baseName
            ) { result in
                if case .failure(let error) = result {
                    alert = AppAlert(title: "Nie udało się zapisać pliku", message: error.localizedDescription)
                }
            }
            .appAlert($alert)
            .task { await refreshAuthorization() }
        }
    }

    // MARK: - Przypomnienie

    private var reminderSection: some View {
        Section {
            Toggle(isOn: Binding(
                get: { reminderEnabled },
                set: { setReminder($0) }
            )) {
                Label("Przypominaj o streaku", systemImage: "flame")
            }
            .accessibilityIdentifier("reminderToggle")

            if reminderEnabled {
                DatePicker("Godzina", selection: reminderTime, displayedComponents: .hourAndMinute)
                    .accessibilityIdentifier("reminderTimePicker")
            }

            if notificationsDenied {
                Button("Włącz powiadomienia w Ustawieniach iOS") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                        openURL(url)
                    }
                }
            }
        } header: {
            Text("Przypomnienie")
        } footer: {
            Text(notificationsDenied
                 ? "Fiszki nie mogą wysyłać powiadomień. Zezwól na nie w Ustawieniach iOS."
                 : "Codziennie o tej godzinie, jeśli w którejś grupie dzień nie jest jeszcze zaliczony. Gdy wszystko masz zrobione, przypomnienie się nie pojawi.")
        }
    }

    private var reminderTime: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(
                    bySettingHour: reminderMinutes / 60, minute: reminderMinutes % 60, second: 0, of: .now
                ) ?? .now
            },
            set: { date in
                let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                reminderMinutes = (c.hour ?? 19) * 60 + (c.minute ?? 0)
                reschedule()
            }
        )
    }

    private func setReminder(_ on: Bool) {
        guard on else {
            reminderEnabled = false
            reschedule()
            return
        }
        Task { @MainActor in
            let granted = await StreakReminderScheduler.requestAuthorization()
            reminderEnabled = granted
            notificationsDenied = !granted
            reschedule()
        }
    }

    private func refreshAuthorization() async {
        let status = await StreakReminderScheduler.authorizationStatus()
        notificationsDenied = reminderEnabled && status == .denied
    }

    private func reschedule() {
        Task { @MainActor in
            await StreakReminderScheduler.reschedule(context: context)
        }
    }

    // MARK: - Przykładowy plik

    private var sampleSection: some View {
        Section {
            ScrollView(.horizontal) {
                Text(SampleData.json)
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundStyle(Theme.textPrimary)
                    .textSelection(.enabled)
                    .fixedSize()
                    .padding(.vertical, 8)
            }
            .scrollIndicators(.hidden)
            .accessibilityIdentifier("sampleJSON")

            Button(action: copy) {
                Label(copied ? "Skopiowano" : "Kopiuj JSON", systemImage: copied ? "checkmark" : "doc.on.doc")
            }
            .accessibilityIdentifier("copySampleButton")

            Button {
                exporting = true
            } label: {
                Label("Pobierz plik \(SampleJSONDocument.fileName)", systemImage: "arrow.down.doc")
            }
            .accessibilityIdentifier("downloadSampleButton")

            ShareLink(item: SampleJSONFile(), preview: SharePreview(SampleJSONDocument.fileName)) {
                Label("Udostępnij plik", systemImage: "square.and.arrow.up")
            }
        } header: {
            Text("Przykładowy plik JSON")
        } footer: {
            Text("Tak wygląda plik do importu: nazwa grupy, opcjonalne emoji i lista fiszek z polami „front” (pytanie) i „back” (odpowiedź). Kilka grup naraz to tablica takich obiektów: [ {…}, {…} ].")
        }
    }

    private func copy() {
        UIPasteboard.general.string = SampleData.json
        withAnimation(.app(0.15)) { copied = true }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            withAnimation(.app(0.15)) { copied = false }
        }
    }
}

/// Przykładowy plik do zapisania w aplikacji Pliki.
struct SampleJSONDocument: FileDocument {
    static let baseName = "przyklad-fiszki"
    static let fileName = baseName + ".json"
    static var readableContentTypes: [UTType] { [.json] }

    init() {}

    init(configuration: ReadConfiguration) throws {}

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(SampleData.json.utf8))
    }
}

/// Przykładowy plik do udostępnienia (AirDrop, Wiadomości, „Zachowaj w Plikach”).
struct SampleJSONFile: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { _ in
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(SampleJSONDocument.fileName)
            try Data(SampleData.json.utf8).write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}
