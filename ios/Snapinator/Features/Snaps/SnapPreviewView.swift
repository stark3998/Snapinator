import SwiftUI

struct SnapPreviewView: View {
    let imageData: Data
    var namespace: Namespace.ID
    @Environment(\.dismiss) var dismiss
    @State private var showRecipientPicker = false

    var body: some View {
        ZStack {
            Color.snapDark.ignoresSafeArea()

            if let uiImage = UIImage(data: imageData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
                    .ignoresSafeArea()
                    .matchedGeometryEffect(id: "snap_preview", in: namespace)
            }

            VStack {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.title2.bold())
                            .foregroundStyle(.white)
                            .padding(12)
                            .background(Color.black.opacity(0.4))
                            .clipShape(Circle())
                    }
                    Spacer()
                }
                .padding()

                Spacer()

                Button {
                    showRecipientPicker = true
                } label: {
                    HStack {
                        Image(systemName: "paperplane.fill")
                        Text("Send Snap")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.snapYellow)
                    .foregroundStyle(Color.snapDark)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 48)
            }
        }
        .sheet(isPresented: $showRecipientPicker) {
            RecipientPickerView(imageData: imageData)
        }
    }
}

struct RecipientPickerView: View {
    let imageData: Data
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            List {
                Text("Select a conversation to send this snap")
                    .foregroundStyle(.secondary)
            }
            .navigationTitle("Send To")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
