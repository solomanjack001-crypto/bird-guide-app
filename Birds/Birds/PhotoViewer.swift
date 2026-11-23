import Kingfisher
import SwiftUI

/// Full-screen photo viewer (泉 2026-11-20): tapping a gallery
/// slide opens the original image large; swipe to switch slides
/// (real photos first, our own sticker last when the species has
/// one — the same list as the detail gallery), pinch or
/// double-tap to zoom, drag to pan while zoomed. A nil stickerURL
/// means no sticker slide; photos + nil sticker (a species with
/// neither) degrades to a single silhouette page.
struct PhotoViewerView: View {
    let photos: [BirdPhoto]
    let stickerURL: String?
    let startIndex: Int
    @Environment(\.dismiss) private var dismiss
    @State private var index: Int

    init(photos: [BirdPhoto], stickerURL: String?, startIndex: Int) {
        self.photos = photos
        self.stickerURL = stickerURL
        self.startIndex = startIndex
        _index = State(initialValue: startIndex)
    }

    private var slideCount: Int { photos.count + (stickerURL != nil ? 1 : 0) }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if slideCount > 0 {
                TabView(selection: $index) {
                    ForEach(Array(photos.enumerated()), id: \.element.id) { i, photo in
                        ZoomablePhoto(urlString: photo.url)
                            .tag(i)
                    }
                    if let stickerURL {
                        // Sticker slide: the cutout is transparent,
                        // so it sits on the app's pale page tint
                        // instead of black.
                        ZStack {
                            Color(red: 0.937, green: 0.973, blue: 0.961)
                                .ignoresSafeArea()
                            CutoutView(urlString: stickerURL, height: 420)
                                .padding(24)
                        }
                        .tag(photos.count)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            } else {
                // No photos and no own sticker: one placeholder page.
                ZStack {
                    Color(red: 0.937, green: 0.973, blue: 0.961)
                        .ignoresSafeArea()
                    CutoutView(urlString: nil, height: 420)
                        .padding(24)
                }
            }

            VStack {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(Color.black.opacity(0.45), in: Circle())
                    }
                    Spacer()
                    if slideCount > 0 {
                        Text("\(index + 1) / \(slideCount)")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color.black.opacity(0.45), in: Capsule())
                    }
                }
                Spacer()
                if photos.indices.contains(index) {
                    Text(photos[index].creditLine)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.45), in: Capsule())
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }
}

/// One zoomable full-resolution photo page. The image loads with
/// no downsampling processor — this is the "view original" surface.
private struct ZoomablePhoto: View {
    let urlString: String
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        GeometryReader { geo in
            Group {
                if let url = URL(string: urlString) {
                    KFImage(url)
                        .placeholder {
                            BirdPlaceholder(seed: urlString, ratio: 0.70)
                                .frame(width: geo.size.width, height: geo.size.height)
                        }
                        .fade(duration: 0.2)
                        .resizable()
                        .scaledToFit()
                        .frame(width: geo.size.width, height: geo.size.height)
                }
            }
            .scaleEffect(scale)
            .offset(offset)
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                withAnimation(.easeInOut(duration: 0.25)) {
                    if scale > 1.01 {
                        scale = 1; lastScale = 1
                        offset = .zero; lastOffset = .zero
                    } else {
                        scale = 2.5; lastScale = 2.5
                    }
                }
            }
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { value in
                        scale = min(max(lastScale * value, 1), 5)
                    }
                    .onEnded { _ in
                        lastScale = scale
                        if scale < 1.05 {
                            withAnimation {
                                scale = 1; lastScale = 1
                                offset = .zero; lastOffset = .zero
                            }
                        }
                    }
            )
            // The pan drag is armed ONLY while zoomed. Left always
            // on, it swallows every horizontal drag and the TabView
            // can never page (泉 2026-11-21: viewer stuck on the
            // first photo). At scale 1 the mask disables it, so
            // swipes belong to the pager; zoomed in, the drag wins
            // over the pager and pans the photo.
            .gesture(
                DragGesture()
                    .onChanged { value in
                        offset = CGSize(
                            width: lastOffset.width + value.translation.width,
                            height: lastOffset.height + value.translation.height)
                    }
                    .onEnded { _ in lastOffset = offset },
                including: scale > 1.01 ? .all : .none
            )
        }
    }
}
