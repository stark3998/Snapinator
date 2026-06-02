import SwiftUI

struct ConversationThreadView: View {
    @State var viewModel: ConversationThreadViewModel
    @State private var draftText = ""
    @State private var showBackgroundPicker = false
    @State private var burstOrigin: CGPoint = .zero
    @State private var burst = false
    @Namespace private var bottomAnchor

    var body: some View {
        ZStack {
            backgroundLayer
            chatLayer

            // Particle burst overlay — zero cost when not playing
            GeometryReader { geo in
                ParticleBurstView(origin: CGPoint(
                    x: geo.size.width - 40,
                    y: geo.size.height - 60
                ))
                .id("burst-\(burst)")
            }
            .allowsHitTesting(false)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                HStack(spacing: 8) {
                    AvatarView(name: viewModel.participantName, size: 32)
                    Text(viewModel.participantName)
                        .font(.headline)
                        .foregroundStyle(.white)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showBackgroundPicker = true
                } label: {
                    Image(systemName: "photo.on.rectangle")
                        .foregroundStyle(Color.snapYellow)
                }
            }
        }
        .task { await viewModel.onAppear() }
        .sheet(isPresented: $showBackgroundPicker) {
            BackgroundPickerView(viewModel: viewModel)
        }
    }

    // MARK: - Layers

    private var backgroundLayer: some View {
        Group {
            if let bg = viewModel.backgroundImageData, let uiImage = UIImage(data: bg) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                    .overlay(.black.opacity(0.35).ignoresSafeArea())
            } else {
                Color.snapDark.ignoresSafeArea()
            }
        }
    }

    private var chatLayer: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(viewModel.messages) { message in
                            MessageBubbleView(message: message, isOutgoing: message.isOutgoing)
                                .id(message.id)
                                .transition(.asymmetric(
                                    insertion: .scale(scale: 0.82, anchor: message.isOutgoing ? .bottomTrailing : .bottomLeading)
                                        .combined(with: .opacity)
                                        .animation(.spring(response: 0.38, dampingFraction: 0.72)),
                                    removal: .opacity.animation(.easeOut(duration: 0.18))
                                ))
                        }

                        if viewModel.isTyping {
                            HStack {
                                TypingIndicatorView()
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .transition(.scale(scale: 0.85).combined(with: .opacity))
                        }

                        Color.clear.frame(height: 1).id("bottom")
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 12)
                }
                .onChange(of: viewModel.messages.count) { _, _ in
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
            }

            inputBar
        }
    }

    private var inputBar: some View {
        HStack(spacing: 12) {
            TextField("Message...", text: $draftText)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                // iOS 26: glass effect on input field
                .background(.ultraThinMaterial, in: Capsule())
                .foregroundStyle(.white)
                .submitLabel(.send)
                .onSubmit { sendMessage() }

            Button(action: sendMessage) {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(draftText.isEmpty ? .white.opacity(0.25) : Color.snapYellow)
                    .contentTransition(.symbolEffect(.replace))
            }
            .disabled(draftText.isEmpty)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: draftText.isEmpty)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        // iOS 26 Liquid Glass input bar
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Divider().opacity(0.15)
        }
    }

    private func sendMessage() {
        let text = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draftText = ""
        HapticEngine.shared.playMessageSent()
        burst.toggle()  // trigger particle burst re-render
        Task { await viewModel.sendMessage(text) }
    }
}

// MARK: - Background Picker

struct BackgroundPickerView: View {
    @Bindable var viewModel: ConversationThreadViewModel
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Text("Personalize your chat")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Button(role: .destructive) {
                    viewModel.clearBackground()
                    dismiss()
                } label: {
                    Label("Remove background", systemImage: "xmark.circle")
                }
            }
            .padding()
            .navigationTitle("Chat Background")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.foregroundStyle(Color.snapYellow)
                }
            }
        }
    }
}
