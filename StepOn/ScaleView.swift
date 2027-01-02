import SwiftUI

struct ScaleView: View {
    @Environment(ScaleLink.self) private var link
    @Environment(ReadingStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var confirming = false

    var body: some View {
        @Bindable var store = store
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Scale", value: link.scaleName)
                    if let expiry = Notices.expiry {
                        LabeledContent("App works until", value: expiry.formatted(date: .abbreviated, time: .shortened))
                    }
                } footer: {
                    Text("Leave Step On in the app switcher. If you swipe it closed, iOS stops waking it for the scale until you open it again.")
                }

                Section {
                    Stepper("Only save \(store.maximum.formatted()) kg and below", value: $store.maximum, in: 30...180, step: 0.5)
                } footer: {
                    Text("Anything heavier is treated as someone else and is not added to your weigh-ins.")
                }

                Section {
                    Stepper("Ask if more than \(store.limit.formatted()) kg different", value: $store.limit, in: 1...20, step: 1)
                } footer: {
                    Text("A weight this far from your last one may be someone else, so Step On asks before counting it.")
                }

                Section {
                    NavigationLink("Scale log") { LogView() }
                    Button("Use a different scale", role: .destructive) { confirming = true }
                } footer: {
                    Text("If a weigh-in is missed, the log shows what the scale sent.")
                }
            }
            .navigationTitle("Scale")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .confirmationDialog("Your weigh-ins are kept. You will need to find a scale again.",
                                isPresented: $confirming, titleVisibility: .visible) {
                Button("Forget this scale", role: .destructive) {
                    dismiss()
                    link.forget()
                }
            }
        }
    }
}

struct LogView: View {
    @Environment(ScaleLink.self) private var link

    var body: some View {
        ScrollView {
            Text(link.log.suffix(200).reversed().joined(separator: "\n"))
                .font(.caption.monospaced())
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .navigationTitle("Scale log")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Copy", systemImage: "doc.on.doc") {
                UIPasteboard.general.string = link.log.joined(separator: "\n")
            }
        }
    }
}
