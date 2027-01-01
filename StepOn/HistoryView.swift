import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

struct HistoryView: View {
    @Environment(ReadingStore.self) private var store

    var body: some View {
        List {
            ForEach(store.mine.reversed()) { reading in
                ReadingRow(reading: reading)
                    .swipeActions {
                        Button("Delete", role: .destructive) { store.delete(reading) }
                    }
            }
        }
        .listStyle(.plain)
        .navigationTitle("Weigh-ins")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ShareLink(item: WeightFile(text: store.csv), preview: SharePreview("Step On weights"))
        }
    }
}

/// The history as a spreadsheet file.
struct WeightFile: Transferable {
    let text: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { file in
            let url = FileManager.default.temporaryDirectory.appending(path: "Step On weights.csv")
            try Data(file.text.utf8).write(to: url)
            return SentTransferredFile(url)
        }
    }
}
