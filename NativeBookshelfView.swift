import SwiftUI
import UIKit

// MARK: - iPadOS 26 Liquid Glass ネイティブ本棚（一覧表示専用・ミニマル構成）

struct NativeBookshelfView: View {
    @ObservedObject var webModel: WebViewModel
    let isDark: Bool
    let topInset: CGFloat

    private let darkBg = Color(red: 0.106, green: 0.114, blue: 0.137)
    private let lightBg = Color(red: 0.953, green: 0.961, blue: 0.973)
    private let accentBlue = Color(red: 0.04, green: 0.45, blue: 0.88)

    private var gridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 156, maximum: 208), spacing: 24, alignment: .top)]
    }

    var body: some View {
        ZStack {
            (isDark ? darkBg : lightBg)
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if webModel.bookshelfFilters.count > 1 {
                        filterChips
                    }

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
                .padding(.top, topInset + 16)
                .padding(.bottom, 40)
            }
        }
        .onAppear {
            webModel.scheduleBookshelfRefresh()
        }
    }

    // MARK: フィルタチップのみ（Liquid Glass）

    private var filterChips: some View {
        SVPGlassContainer(spacing: 8) {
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
                                .frame(height: 36)
                                .svpGlassCapsule(
                                    tint: filter.isSelected ? accentBlue : nil,
                                    interactive: true
                                )
                                .contentShape(Capsule())
                        }
                        .buttonStyle(SVPTapButtonStyle())
                    }
                }
                .padding(.vertical, 2)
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
                        RoundedRectangle(cornerRadius: r, style: .continuous)
                            .fill(isDark ? Color(white: 0.25) : Color(white: 0.92))
                            .overlay(
                                RoundedRectangle(cornerRadius: r, style: .continuous)
                                    .strokeBorder(Color.black.opacity(isDark ? 0.35 : 0.10), lineWidth: 0.6)
                            )
                            .frame(width: max(w - 2, 1), height: max(h - 4, 1))
                            .offset(x: 4, y: 2)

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
                Button("再読み込み") {
                    webModel.scheduleBookshelfRefresh()
                }
                .font(.subheadline.weight(.semibold))
                .svpGlassProminentButton(tint: accentBlue)

                Button("Web 画面を開く（ログイン）") {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        webModel.showWebBookshelfFallback = true
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundColor(.secondary)
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 88)
    }
}
