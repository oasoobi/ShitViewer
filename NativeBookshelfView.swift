import SwiftUI
import UIKit

// MARK: - iPadOS 26 Liquid Glass ネイティブ本棚

struct NativeBookshelfView: View {
    @ObservedObject var webModel: WebViewModel
    let isDark: Bool
    let topInset: CGFloat

    private let darkBg = Color(red: 0.078, green: 0.082, blue: 0.090)
    private let lightBg = Color(red: 0.96, green: 0.97, blue: 0.985)
    private let accentBlue = Color(red: 0.04, green: 0.45, blue: 0.88)

    private var gridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 156, maximum: 208), spacing: 24, alignment: .top)]
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            (isDark ? darkBg : lightBg)
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    headerControls

                    if webModel.bookshelfBooks.isEmpty {
                        emptyOrLoadingView
                    } else {
                        LazyVGrid(columns: gridColumns, spacing: 28) {
                            ForEach(webModel.bookshelfBooks) { book in
                                bookCard(book)
                            }
                        }
                    }
                }
                .padding(.horizontal, 26)
                .padding(.top, topInset + 14)
                .padding(.bottom, webModel.bookshelfFooterItems.isEmpty ? 36 : 112)
            }

            if !webModel.bookshelfFooterItems.isEmpty {
                floatingDock
                    .padding(.bottom, 18)
            }
        }
        .onAppear {
            webModel.refreshBookshelf()
        }
    }

    // MARK: 上部ネイティブ Liquid Glass フィルタ・操作バー

    private var headerControls: some View {
        SVPGlassContainer(spacing: 10) {
            HStack(spacing: 10) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(webModel.bookshelfFilters) { filter in
                            Button {
                                webModel.clickBookshelfFilter(index: filter.id)
                            } label: {
                                Text(filter.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(filter.isSelected ? .white : .primary)
                                    .padding(.horizontal, 16)
                                    .frame(height: 38)
                                    .svpGlassCapsule(
                                        tint: filter.isSelected ? accentBlue : nil,
                                        interactive: true
                                    )
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(SVPTapButtonStyle())
                        }

                        if webModel.bookshelfHasAddShelf {
                            Button {
                                webModel.clickBookshelfAddShelf()
                            } label: {
                                Image(systemName: "plus")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundColor(.primary)
                                    .frame(width: 38, height: 38)
                                    .svpGlassCircle(interactive: true)
                            }
                            .buttonStyle(SVPTapButtonStyle())
                            .accessibilityLabel("My本棚を追加")
                        }
                    }
                    .padding(.vertical, 2)
                }

                Spacer(minLength: 4)

                HStack(spacing: 6) {
                    if webModel.bookshelfHasSort {
                        Button {
                            webModel.clickBookshelfSort()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "arrow.up.arrow.down")
                                    .font(.caption.weight(.semibold))
                                Text("並べ替え")
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(1)
                            }
                            .foregroundColor(.primary)
                            .padding(.horizontal, 12)
                            .frame(height: 38)
                            .svpGlassCapsule(interactive: true)
                        }
                        .buttonStyle(SVPTapButtonStyle())
                    }

                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            webModel.showWebBookshelfFallback = true
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "globe")
                                .font(.caption.weight(.semibold))
                            Text("Web表示")
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                        }
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 12)
                        .frame(height: 38)
                        .svpGlassCapsule(interactive: true)
                    }
                    .buttonStyle(SVPTapButtonStyle())
                    .accessibilityLabel("Web 元の表示に切替")
                }
            }
        }
    }

    // MARK: 教材ブックカード（重なり紙束＋認証済み表紙画像）

    private func bookCard(_ book: BookshelfBookItem) -> some View {
        let cover = webModel.bookshelfCoverImages[book.imageURL]

        return Button {
            webModel.clickBookshelfBook(index: book.id)
        } label: {
            VStack(spacing: 11) {
                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    let r = max(8, w * 0.052)

                    ZStack(alignment: .leading) {
                        // 右側に少し覗く紙の束
                        RoundedRectangle(cornerRadius: r, style: .continuous)
                            .fill(isDark ? Color(white: 0.25) : Color(white: 0.92))
                            .overlay(
                                RoundedRectangle(cornerRadius: r, style: .continuous)
                                    .strokeBorder(Color.black.opacity(isDark ? 0.35 : 0.10), lineWidth: 0.6)
                            )
                            .frame(width: max(w - 2, 1), height: max(h - 4, 1))
                            .offset(x: 4, y: 2)

                        // 表紙画像本体（ダークモードでも反転しない）
                        Group {
                            if let cover = cover {
                                Image(uiImage: cover)
                                    .resizable()
                                    .scaledToFill()
                            } else {
                                ZStack {
                                    RoundedRectangle(cornerRadius: r, style: .continuous)
                                        .fill(isDark ? Color.white.opacity(0.08) : Color.white)
                                    VStack(spacing: 8) {
                                        Image(systemName: "book.closed.fill")
                                            .font(.title.weight(.light))
                                            .foregroundColor(.secondary.opacity(0.6))
                                        if webModel.isLoading {
                                            ProgressView()
                                                .scaleEffect(0.8)
                                        }
                                    }
                                }
                            }
                        }
                        .frame(width: max(w - 4, 1), height: h)
                        .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
                        .overlay(alignment: .leading) {
                            // 左側のうっすら背表紙ハイライト
                            LinearGradient(
                                colors: [Color.black.opacity(0.14), Color.white.opacity(0.06), Color.clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            .frame(width: 12)
                            .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: r, style: .continuous)
                                .strokeBorder(isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.08), lineWidth: 0.75)
                        )
                        .shadow(
                            color: Color.black.opacity(isDark ? 0.42 : 0.14),
                            radius: isDark ? 12 : 8,
                            x: 0,
                            y: 5
                        )
                    }
                }
                .aspectRatio(0.72, contentMode: .fit)

                Text(book.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .top)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(SVPTapButtonStyle())
    }

    // MARK: 下部フローティング Liquid Glass ドック

    private var floatingDock: some View {
        SVPGlassContainer(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(webModel.bookshelfFooterItems) { item in
                    Button {
                        webModel.clickBookshelfFooter(index: item.id)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: footerSymbol(for: item.title))
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(accentBlue)
                            Text(item.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.primary)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 42)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(SVPTapButtonStyle())
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .svpGlassCapsule(interactive: true)
            .shadow(color: Color.black.opacity(isDark ? 0.36 : 0.12), radius: 14, x: 0, y: 6)
        }
        .padding(.horizontal, 16)
    }

    private func footerSymbol(for title: String) -> String {
        if title.contains("演習") { return "pencil.and.list.clipboard" }
        if title.contains("宿題") { return "tray.full" }
        if title.contains("管理") { return "books.vertical" }
        if title.contains("設定") { return "gearshape" }
        return "square.grid.2x2"
    }

    private var emptyOrLoadingView: some View {
        VStack(spacing: 14) {
            if webModel.isLoading {
                ProgressView()
                    .scaleEffect(1.1)
                Text("本棚を読み込み中…")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            } else {
                Image(systemName: "books.vertical")
                    .font(.system(size: 42, weight: .light))
                    .foregroundColor(.secondary.opacity(0.65))
                Text("教材が見つかりませんでした")
                    .font(.headline)
                    .foregroundColor(.primary)
                Button("Web表示で開く") {
                    webModel.showWebBookshelfFallback = true
                }
                .font(.subheadline.weight(.semibold))
                .svpGlassProminentButton(tint: accentBlue)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 88)
    }
}
