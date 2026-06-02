import AVFoundation
import SwiftUI

struct CameraView: View {
    @State private var viewModel = CameraViewModel()
    @State private var showPreview = false
    @State private var capturedData: Data?
    @Namespace private var snapNamespace

    var body: some View {
        ZStack {
            // Live camera preview — full bleed
            CameraPreviewLayer(session: viewModel.captureSession)
                .ignoresSafeArea()

            // Real-time filter overlay (Metal-rendered)
            if viewModel.filteredImage != nil {
                FilteredPreviewView(viewModel: viewModel)
                    .ignoresSafeArea()
            }

            VStack {
                // Top controls
                HStack {
                    Button {
                        viewModel.toggleFlash()
                    } label: {
                        Image(systemName: viewModel.flashMode == .on ? "bolt.fill" : "bolt.slash")
                            .font(.title2)
                            .foregroundStyle(.white)
                            .shadow(radius: 4)
                    }
                    Spacer()
                    Button {
                        Task { await viewModel.flipCamera() }
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath.camera")
                            .font(.title2)
                            .foregroundStyle(.white)
                            .shadow(radius: 4)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)

                Spacer()

                // Filter picker
                FilterCarouselView(selectedFilter: $viewModel.selectedFilter)
                    .padding(.bottom, 16)

                // Shutter button
                ShutterButton {
                    Task {
                        capturedData = try? await viewModel.capture()
                        if capturedData != nil { showPreview = true }
                    }
                }
                .padding(.bottom, 40)
            }
        }
        .gesture(
            MagnificationGesture()
                .onChanged { scale in viewModel.updateZoom(scale: scale) }
        )
        .task { await viewModel.startCamera() }
        .fullScreenCover(isPresented: $showPreview) {
            if let data = capturedData {
                SnapPreviewView(imageData: data, namespace: snapNamespace)
            }
        }
    }
}

struct ShutterButton: View {
    let action: () -> Void
    @State private var isPressed = false

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(.white)
                    .frame(width: 76, height: 76)
                    .scaleEffect(isPressed ? 0.92 : 1.0)
                Circle()
                    .stroke(.white, lineWidth: 4)
                    .frame(width: 88, height: 88)
            }
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in isPressed = true }
                .onEnded { _ in isPressed = false }
        )
        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isPressed)
    }
}

struct FilterCarouselView: View {
    @Binding var selectedFilter: FilterType

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(FilterType.allCases, id: \.self) { filter in
                    FilterChip(filter: filter, isSelected: selectedFilter == filter) {
                        withAnimation(.spring(response: 0.3)) {
                            selectedFilter = filter
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
        }
    }
}

struct FilterChip: View {
    let filter: FilterType
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Text(filter.displayName)
            .font(.caption.bold())
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(isSelected ? Color.snapYellow : Color.white.opacity(0.2))
            .foregroundStyle(isSelected ? Color.snapDark : .white)
            .clipShape(Capsule())
            .onTapGesture(perform: onTap)
    }
}
