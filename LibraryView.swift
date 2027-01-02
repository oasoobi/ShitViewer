import SwiftUI
import UIKit
import PencilKit
import UniformTypeIdentifiers

// MARK: - サイドバー項目・並び順

enum LibrarySidebarTab: String, CaseIterable, Identifiable, Hashable {
    case documents
    case favorites
    case assignments
    case pdfs
    case looseLeaf
    case whiteboard

    var id: String { rawValue }

    var title: String {
        switch self {
        case .documents: return "書類"
        case .favorites: return "よく使う項目"
        case .assignments: return "未完了の問題"
        case .pdfs: return "PDF"
        case .looseLeaf: return "ルーズリーフ"
        case .whiteboard: return "ホワイトボード"
        }
    }

    var symbolName: String {
        switch self {
        case .documents: return "folder"
        case .favorites: return "star"
        case .assignments: return "checklist"
        case .pdfs: return "doc.richtext"
        case .looseLeaf: return "note.text"
        case .whiteboard: return "scribble.variable"
        }
    }
}

enum LibrarySidebarSelection: Hashable {
    case tab(LibrarySidebarTab)
    case folder(UUID)
}

enum LibrarySortOrder: String, CaseIterable, Identifiable {
    case updated
    case created
    case title

    var id: String { rawValue }

    var label: String {
        switch self {
        case .updated: return "更新日順"
        case .created: return "作成日順"
        case .title: return "名前順"
        }
    }

    var symbolName: String {
        switch self {
        case .updated: return "clock"
        case .created: return "calendar"
        case .title: return "textformat"
        }
    }
}

private let svpCoverPalette: [(name: String, hex: String)] = [
    ("スカイ", "#4AD0F5"),
    ("ブルー", "#3B82F6"),
    ("ミント", "#34D399"),
    ("コーラル", "#FB7185"),
    ("アンバー", "#FBBF24"),
    ("ラベンダー", "#A78BFA"),
    ("ネイビー", "#1E3A5F"),
    ("チャコール", "#334155")
]

// MARK: - Color Hex ヘルパー

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let r, g, b: Double
        if cleaned.count == 6 {
            r = Double((value >> 16) & 0xFF) / 255.0
            g = Double((value >> 8) & 0xFF) / 255.0
            b = Double(value & 0xFF) / 255.0
        } else {
            r = 0.29; g = 0.82; b = 0.96
        }
        self.init(red: r, green: g, blue: b)
    }

    func darkened(by amount: Double = 0.18) -> Color {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard ui.getRed(&r, green: &g, blue: &b, alpha: &a) else { return self }
        let factor = CGFloat(max(0, 1 - amount))
        return Color(red: Double(r * factor), green: Double(g * factor), blue: Double(b * factor), opacity: Double(a))
    }
}

// MARK: - GoodNotes 6 風 物理ノート表紙＆冊子サムネイル

private struct NotebookCoverView: View {
    let note: NoteItem
    let thumbnail: UIImage
    let isDark: Bool
    let hasStrokes: Bool
    let assignmentSummary: (done: Int, total: Int)?
    let looseLeafCount: Int

    private var coverHex: String {
        if let hex = note.coverColorHex, !hex.isEmpty {
            return hex
        }
        let idx = abs(note.id.hashValue) % svpCoverPalette.count
        return svpCoverPalette[idx].hex
    }

    var body: some View {
        if note.isBinder {
            binderCoverView
        } else if note.hasPDF {
            pdfBookletView
        } else if note.isScratchpad {
            looseLeafSheetView
        } else {
            boundNotebookView
        }
    }

    private var binderCoverView: some View {
        let accent = Color(hex: note.coverColorHex ?? "#14B8A6")
        let sheetCount = note.binderSheetIDs?.count ?? 0
        let bodyTop = isDark ? Color(red: 0.16, green: 0.19, blue: 0.22) : Color(red: 0.965, green: 0.985, blue: 0.985)
        let bodyBottom = isDark ? Color(red: 0.12, green: 0.145, blue: 0.17) : Color(red: 0.915, green: 0.955, blue: 0.955)
        let paperEdge = isDark ? Color(white: 0.42) : Color(white: 0.97)

        return GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let mini = w < 72
            let r: CGFloat = mini ? max(4, w * 0.14) : 9
            let spineW: CGFloat = mini ? max(6, w * 0.19) : max(14, w * 0.14)

            ZStack(alignment: .leading) {
                // 背後に重なるシート束
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .fill(paperEdge)
                    .overlay(
                        RoundedRectangle(cornerRadius: r, style: .continuous)
                            .strokeBorder(Color.black.opacity(isDark ? 0.4 : 0.10), lineWidth: 0.6)
                    )
                    .frame(width: max(w - (mini ? 2 : 5), 1), height: max(h - (mini ? 3 : 6), 1))
                    .offset(x: mini ? 2 : 5, y: mini ? 1.5 : 3)

                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .fill(paperEdge.opacity(0.95))
                    .overlay(
                        RoundedRectangle(cornerRadius: r, style: .continuous)
                            .strokeBorder(Color.black.opacity(isDark ? 0.35 : 0.10), lineWidth: 0.6)
                    )
                    .frame(width: max(w - (mini ? 3 : 8), 1), height: max(h - (mini ? 1.5 : 3), 1))
                    .offset(x: mini ? 1 : 2.5, y: mini ? 0.8 : 1.5)

                // バインダー本体表紙
                ZStack(alignment: .leading) {
                    LinearGradient(
                        colors: [bodyTop, bodyBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )

                    // 左背バンド
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [accent, accent.opacity(0.82)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: spineW)

                    // メタルリング表現
                    VStack(spacing: mini ? max(3, h * 0.10) : max(7, h * 0.08)) {
                        ForEach(0..<(mini ? 4 : 6), id: \.self) { _ in
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [Color(white: 0.92), Color(white: 0.62)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .frame(width: mini ? max(5, w * 0.16) : max(12, w * 0.12), height: mini ? 2.5 : 4.5)
                                .shadow(color: .black.opacity(0.25), radius: 1, x: 0, y: 0.5)
                        }
                    }
                    .padding(.leading, mini ? 1 : max(2, spineW * 0.25))

                    if !mini {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(alignment: .top) {
                                if note.isPinned {
                                    Image(systemName: "star.fill")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(.yellow)
                                        .padding(5)
                                        .background(Color.black.opacity(0.45), in: Circle())
                                }
                                Spacer()
                                Text("バインダー")
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(accent.opacity(0.92), in: Capsule())
                            }
                            Spacer()
                            Text("\(sheetCount) 枚")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundColor(isDark ? .white.opacity(0.92) : .primary.opacity(0.80))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2.5)
                                .background((isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.08)), in: Capsule())
                        }
                        .padding(.leading, spineW + 7)
                        .padding(.trailing, 7)
                        .padding(.vertical, 7)
                    }
                }
                .frame(width: max(w - (mini ? 2 : 5), 1), height: h)
                .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: r, style: .continuous)
                        .strokeBorder(isDark ? Color.white.opacity(0.16) : Color.black.opacity(0.10), lineWidth: mini ? 0.5 : 0.75)
                )
                .shadow(color: Color.black.opacity(isDark ? 0.36 : 0.12), radius: mini ? 2 : 7, x: 0, y: mini ? 1 : 4)
            }
        }
        .aspectRatio(0.76, contentMode: .fit)
    }

    private var boundNotebookView: some View {
        let accent = Color(hex: coverHex)
        let bodyTop = isDark ? Color(red: 0.94, green: 0.955, blue: 0.975) : Color(red: 0.975, green: 0.985, blue: 0.998)
        let bodyBottom = isDark ? Color(red: 0.90, green: 0.92, blue: 0.95) : Color(red: 0.945, green: 0.96, blue: 0.982)
        let paperEdge = isDark ? Color(white: 0.78) : Color(white: 0.91)

        return GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let mini = w < 72
            let r: CGFloat = mini ? max(4, w * 0.14) : 8
            let paperPeek: CGFloat = mini ? 2.0 : 3.0
            let spineW: CGFloat = mini ? max(4, w * 0.14) : max(8, w * 0.088)
            let coverW = max(w - paperPeek, 1)
            let bodyW = max(coverW - spineW, 1)
            let ruleInset: CGFloat = mini ? 4 : max(10, w * 0.11)

            ZStack(alignment: .leading) {
                // 右端からのぞく紙束エッジ
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .fill(paperEdge)
                    .overlay(
                        RoundedRectangle(cornerRadius: r, style: .continuous)
                            .strokeBorder(Color.black.opacity(isDark ? 0.28 : 0.08), lineWidth: 0.5)
                    )
                    .frame(width: max(w - 1, 1), height: max(h - (mini ? 1 : 2), 1))
                    .offset(x: 1, y: mini ? 0.5 : 1)
                    .shadow(color: Color.black.opacity(isDark ? 0.34 : 0.10), radius: mini ? 2 : 6, x: 0, y: mini ? 1 : 3)

                // 白ボディ＋カラー背テープ＋同系色極細横罫（丸み維持・ロゴなし）
                HStack(spacing: 0) {
                    // 左端カラー背テープ
                    ZStack(alignment: .trailing) {
                        LinearGradient(
                            colors: [accent.lightened(by: 0.06), accent],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        Rectangle()
                            .fill(Color.black.opacity(0.08))
                            .frame(width: 0.5)
                    }
                    .frame(width: spineW, height: h)

                    // クリーンな白表紙面
                    ZStack(alignment: .topLeading) {
                        LinearGradient(
                            colors: [bodyTop, bodyBottom],
                            startPoint: .top,
                            endPoint: .bottom
                        )

                        if mini {
                            // リスト行ミニアイコン用: 極細横罫 3 本
                            VStack(spacing: 3) {
                                Rectangle()
                                    .fill(accent.opacity(0.42))
                                    .frame(height: 1)
                                Rectangle()
                                    .fill(accent.opacity(0.24))
                                    .frame(height: 0.7)
                                Rectangle()
                                    .fill(accent.opacity(0.24))
                                    .frame(height: 0.7)
                            }
                            .padding(.horizontal, ruleInset)
                            .padding(.top, h * 0.30)
                        } else {
                            // 全カード共通: 左上ピン留め星＋右上バッジ
                            HStack(alignment: .top) {
                                if note.isPinned {
                                    Image(systemName: "star.fill")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(.yellow)
                                        .padding(4.5)
                                        .background(Color.black.opacity(0.45), in: Circle())
                                }
                                Spacer()
                                Text("ノート")
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(accent.opacity(0.92), in: Capsule())
                            }
                            .padding(.top, 7)
                            .padding(.horizontal, 7)

                            // 上部のタイトル用 1 本線（ロゴなし）
                            VStack(spacing: 0) {
                                Spacer()
                                    .frame(height: h * 0.27)
                                Rectangle()
                                    .fill(accent.opacity(0.42))
                                    .frame(height: 0.8)
                                    .padding(.horizontal, ruleInset)
                                Spacer()
                            }

                            // 中央の極細 5 段罫線（または書き込みプレビュー）
                            if hasStrokes {
                                VStack {
                                    Spacer()
                                        .frame(height: h * 0.34)
                                    Image(uiImage: thumbnail)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: max(bodyW - ruleInset * 2, 1), height: h * 0.40)
                                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                                .strokeBorder(accent.opacity(0.22), lineWidth: 0.6)
                                        )
                                        .padding(.horizontal, ruleInset)
                                    Spacer()
                                }
                            } else {
                                VStack(spacing: max(6, h * 0.048)) {
                                    ForEach(0..<5, id: \.self) { _ in
                                        Rectangle()
                                            .fill(accent.opacity(0.20))
                                            .frame(height: 0.6)
                                    }
                                }
                                .padding(.horizontal, ruleInset)
                                .padding(.top, h * 0.45)
                            }

                            // 下部の控えめな用紙スペック表示（ロゴなし）
                            VStack {
                                Spacer()
                                HStack(spacing: 3) {
                                    Image(systemName: note.paperStyle == .grid ? "grid" : (note.paperStyle == .dots ? "circle.grid.2x2" : "line.3.horizontal"))
                                        .font(.system(size: max(6.5, w * 0.056), weight: .medium))
                                    Text(note.paperStyle.title)
                                        .font(.system(size: max(6.5, w * 0.056), weight: .medium))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.65)
                                        .fixedSize(horizontal: true, vertical: false)
                                    Spacer()
                                    if looseLeafCount > 0 {
                                        HStack(spacing: 1.5) {
                                            Image(systemName: "note.text")
                                                .font(.system(size: 7, weight: .bold))
                                            Text("\(looseLeafCount)")
                                                .font(.system(size: 7, weight: .bold))
                                        }
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 1.5)
                                        .background(Color.teal.opacity(0.92), in: Capsule())
                                    }
                                }
                                .foregroundColor(accent.opacity(0.55))
                                .padding(.horizontal, ruleInset)
                                .padding(.bottom, max(7, h * 0.055))
                            }
                        }
                    }
                    .frame(width: bodyW, height: h)
                }
                .frame(width: coverW, height: h)
                .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: r, style: .continuous)
                        .strokeBorder(accent.opacity(isDark ? 0.22 : 0.14), lineWidth: 0.6)
                )
            }
        }
        .aspectRatio(0.74, contentMode: .fit)
    }

    private var pdfBookletView: some View {
        let paperEdge = isDark ? Color(white: 0.24) : Color(white: 0.94)
        return GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let mini = w < 72
            let r: CGFloat = mini ? max(4, w * 0.14) : max(8, w * 0.05)

            ZStack(alignment: .leading) {
                if note.pdfPageCount > 1 {
                    RoundedRectangle(cornerRadius: r, style: .continuous)
                        .fill(paperEdge)
                        .overlay(
                            RoundedRectangle(cornerRadius: r, style: .continuous)
                                .strokeBorder(Color.black.opacity(isDark ? 0.35 : 0.10), lineWidth: 0.6)
                        )
                        .frame(width: max(w - (mini ? 1 : 2), 1), height: max(h - (mini ? 2 : 4), 1))
                        .offset(x: mini ? 2 : 4, y: mini ? 1 : 2)
                }

                ZStack {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .scaledToFill()
                        .frame(width: max(w - (mini ? 2 : 4), 1), height: h)
                        .clipped()

                    if !mini {
                        VStack {
                            HStack(alignment: .top) {
                                if note.isPinned {
                                    Image(systemName: "star.fill")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(.yellow)
                                        .padding(5)
                                        .background(Color.black.opacity(0.54), in: Circle())
                                }

                                Spacer()

                                Text("PDF · \(note.pdfPageCount)p")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(Color.red.opacity(0.86), in: Capsule())
                            }
                            .padding(7)

                            Spacer()

                            HStack(alignment: .bottom) {
                                if let summary = assignmentSummary {
                                    Text("課題 \(summary.done)/\(summary.total)")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background(
                                            (summary.done == summary.total ? Color.green : Color.accentColor).opacity(0.92),
                                            in: Capsule()
                                        )
                                }
                                Spacer()
                                if looseLeafCount > 0 {
                                    HStack(spacing: 2) {
                                        Image(systemName: "note.text")
                                            .font(.system(size: 9, weight: .bold))
                                        Text("\(looseLeafCount)")
                                            .font(.system(size: 9, weight: .bold))
                                    }
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(Color.teal.opacity(0.92), in: Capsule())
                                }
                            }
                            .padding(7)
                        }
                    }
                }
                .frame(width: max(w - (mini ? 2 : 4), 1), height: h)
                .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: r, style: .continuous)
                        .strokeBorder(isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.10), lineWidth: mini ? 0.5 : 0.75)
                )
                .shadow(color: Color.black.opacity(isDark ? 0.36 : 0.12), radius: mini ? 2 : 7, x: 0, y: mini ? 1 : 4)
            }
        }
        .aspectRatio(0.76, contentMode: .fit)
    }

    private var looseLeafSheetView: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let mini = w < 72
            let r: CGFloat = mini ? max(4, w * 0.14) : max(8, w * 0.045)

            ZStack(alignment: .leading) {
                Image(uiImage: thumbnail)
                    .resizable()
                    .scaledToFill()
                    .frame(width: w, height: h)
                    .clipped()

                VStack(spacing: h * 0.085) {
                    ForEach(0..<6, id: \.self) { _ in
                        Circle()
                            .fill(isDark ? Color(red: 0.106, green: 0.114, blue: 0.137) : Color(red: 0.953, green: 0.961, blue: 0.973))
                            .frame(width: max(6, w * 0.042), height: max(6, w * 0.042))
                            .overlay(
                                Circle()
                                    .strokeBorder(isDark ? Color.white.opacity(0.18) : Color.black.opacity(0.16), lineWidth: 0.6)
                            )
                    }
                }
                .padding(.leading, max(7, w * 0.048))

                if !mini {
                    VStack {
                        HStack(alignment: .top) {
                            if note.isPinned {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(.yellow)
                                    .padding(5)
                                    .background(Color.black.opacity(0.45), in: Circle())
                            }
                            Spacer()
                            Text("リーフ")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(Color.teal.opacity(0.92), in: Capsule())
                        }
                        .padding(.top, 7)
                        .padding(.leading, max(16, w * 0.13))
                        .padding(.trailing, 7)
                        Spacer()
                    }
                }
            }
            .frame(width: w, height: h)
            .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .strokeBorder(isDark ? Color.white.opacity(0.24) : Color.black.opacity(0.13), lineWidth: 0.9)
            )
            .shadow(color: Color.black.opacity(isDark ? 0.42 : 0.12), radius: 7, x: 0, y: 4)
        }
        .aspectRatio(0.76, contentMode: .fit)
    }
}

// MARK: - GoodNotes 6 風 連続カーブのフォルダアイコン

private struct GoodNotesFolderBackShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        let r = min(w, h) * 0.13
        let tabTop: CGFloat = 0
        let tabEnd = w * 0.34
        let shoulderEnd = w * 0.45
        let bodyTop = h * 0.135

        var p = Path()
        p.move(to: CGPoint(x: 0, y: r))
        p.addQuadCurve(to: CGPoint(x: r, y: tabTop), control: CGPoint(x: 0, y: tabTop))
        p.addLine(to: CGPoint(x: tabEnd, y: tabTop))
        // なめらかな S 字カーブのタブ肩
        p.addCurve(
            to: CGPoint(x: shoulderEnd, y: bodyTop),
            control1: CGPoint(x: tabEnd + w * 0.055, y: tabTop),
            control2: CGPoint(x: shoulderEnd - w * 0.055, y: bodyTop)
        )
        p.addLine(to: CGPoint(x: w - r, y: bodyTop))
        p.addQuadCurve(to: CGPoint(x: w, y: bodyTop + r), control: CGPoint(x: w, y: bodyTop))
        p.addLine(to: CGPoint(x: w, y: h - r))
        p.addQuadCurve(to: CGPoint(x: w - r, y: h), control: CGPoint(x: w, y: h))
        p.addLine(to: CGPoint(x: r, y: h))
        p.addQuadCurve(to: CGPoint(x: 0, y: h - r), control: CGPoint(x: 0, y: h))
        p.closeSubpath()
        return p
    }
}

private struct GoodNotesFolderFrontShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        let r = min(w, h) * 0.12
        let lipTop = h * 0.165

        var p = Path()
        p.move(to: CGPoint(x: 0, y: lipTop + r))
        p.addQuadCurve(to: CGPoint(x: r, y: lipTop), control: CGPoint(x: 0, y: lipTop))
        p.addLine(to: CGPoint(x: w - r, y: lipTop))
        p.addQuadCurve(to: CGPoint(x: w, y: lipTop + r), control: CGPoint(x: w, y: lipTop))
        p.addLine(to: CGPoint(x: w, y: h - r))
        p.addQuadCurve(to: CGPoint(x: w - r, y: h), control: CGPoint(x: w, y: h))
        p.addLine(to: CGPoint(x: r, y: h))
        p.addQuadCurve(to: CGPoint(x: 0, y: h - r), control: CGPoint(x: 0, y: h))
        p.closeSubpath()
        return p
    }
}

private extension Color {
    func lightened(by amount: Double = 0.18) -> Color {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard ui.getRed(&r, green: &g, blue: &b, alpha: &a) else { return self }
        let t = CGFloat(min(max(amount, 0), 1))
        return Color(
            red: Double(r + (1 - r) * t),
            green: Double(g + (1 - g) * t),
            blue: Double(b + (1 - b) * t),
            opacity: Double(a)
        )
    }
}

private struct GoodNotesFolderTile: View {
    let color: Color
    let count: Int
    let isDark: Bool
    var isTargeted: Bool = false
    var isOpening: Bool = false

    var body: some View {
        let topFace = color.lightened(by: isDark ? 0.12 : 0.30)
        let midFace = color.lightened(by: isDark ? 0.04 : 0.18)
        let backLip = color.darkened(by: isDark ? 0.12 : 0.02)
        let flapAngle: Double = isOpening ? -28 : (isTargeted ? -18 : 0)

        ZStack {
            GoodNotesFolderBackShape()
                .fill(
                    LinearGradient(
                        colors: [backLip.lightened(by: 0.06), backLip.darkened(by: 0.08)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .shadow(
                    color: (isTargeted ? color : Color.black).opacity(isTargeted ? 0.42 : (isDark ? 0.36 : 0.10)),
                    radius: isTargeted ? 12 : (isDark ? 8 : 6),
                    x: 0,
                    y: isTargeted ? 6 : 4
                )

            GoodNotesFolderFrontShape()
                .fill(
                    LinearGradient(
                        colors: [topFace, midFace],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    GoodNotesFolderFrontShape()
                        .stroke(
                            LinearGradient(
                                colors: [Color.white.opacity(isTargeted ? 0.85 : (isDark ? 0.34 : 0.55)), Color.white.opacity(isTargeted ? 0.30 : 0.06)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: isTargeted ? 1.8 : 0.9
                        )
                )
                .rotation3DEffect(
                    .degrees(flapAngle),
                    axis: (x: 1, y: 0, z: 0),
                    anchor: .bottom,
                    perspective: 0.55
                )
        }
        .aspectRatio(1.22, contentMode: .fit)
        .scaleEffect(isOpening ? 1.12 : (isTargeted ? 1.07 : 1.0))
        .animation(.spring(response: 0.28, dampingFraction: 0.72), value: isTargeted)
        .animation(.spring(response: 0.26, dampingFraction: 0.75), value: isOpening)
    }
}

// MARK: - iPadOS 26 標準 NavigationSplitView ホームライブラリ

struct LibraryView: View {
    @ObservedObject var store: NoteStore
    let effectiveIsDark: Bool
    @Binding var sidebarSelection: LibrarySidebarSelection?
    let onOpenNote: (UUID) -> Void
    let onOpenAssignment: (UUID, AssignmentItem) -> Void
    let onOpenWebOnly: () -> Void
    let onOpenSettings: () -> Void

    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var searchText: String = ""
    @State private var sortOrder: LibrarySortOrder = .updated
    @State private var isListMode: Bool = false

    // メモリ上専用（一切保存されない）ホワイトボード状態
    @StateObject private var whiteboardController = WhiteboardController()
    @State private var whiteboardPaperStyle: PaperStyle = .dots
    @State private var whiteboardFingerDraw: Bool = true

    // ドラッグ＆ドロップ・フォルダ開閉アニメーション状態
    @State private var draggingNoteID: UUID? = nil
    @State private var dropTargetFolderID: UUID? = nil
    @State private var dropTargetNoteID: UUID? = nil
    @State private var dropTargetRoot: Bool = false
    @State private var dropTargetFavorites: Bool = false
    @State private var openingFolderID: UUID? = nil

    // モーダル / アラート状態
    @State private var showPDFImporter = false
    @State private var pdfImportError: String? = nil
    @State private var showPackageImporter = false
    @State private var shareItems: [Any] = []
    @State private var showShareSheet = false
    @State private var packageAlertTitle: String = ""
    @State private var packageAlertMessage: String? = nil
    @State private var savedWhiteboardNoteID: UUID? = nil

    @State private var showNewLooseLeafSheet = false
    @State private var newLooseLeafTitle: String = ""
    @State private var newLooseLeafStyle: PaperStyle = .grid
    @State private var newLooseLeafSize: LooseLeafPaperSize = .a4
    @State private var newLooseLeafLandscape: Bool = false

    @State private var showNewFolderAlert = false
    @State private var newFolderName: String = ""
    @State private var newFolderColorHex: String = "#3B82F6"

    @State private var renameFolderTarget: NoteFolder? = nil
    @State private var renameFolderText: String = ""
    @State private var deleteFolderTarget: NoteFolder? = nil

    @State private var renameNoteTarget: NoteItem? = nil
    @State private var renameNoteText: String = ""
    @State private var deleteNoteTarget: NoteItem? = nil

    // 一括選択・バインダー作成状態
    @State private var isSelecting: Bool = false
    @State private var selectedNoteIDs: Set<UUID> = []
    @State private var selectedFolderIDs: Set<UUID> = []
    @State private var showBulkDeleteConfirm: Bool = false
    @State private var showNewBinderAlert: Bool = false
    @State private var newBinderTitle: String = ""
    @State private var pendingBinderSheetIDs: [UUID] = []

    private var selectedTotalCount: Int {
        selectedNoteIDs.count + selectedFolderIDs.count
    }

    private var selectedBindableSheetIDs: [UUID] {
        visibleNotes
            .filter { selectedNoteIDs.contains($0.id) && !$0.isBinder && !$0.hasPDF }
            .map(\.id)
    }

    private var canSelectItems: Bool {
        activeTab != .assignments && activeTab != .whiteboard && !(visibleFolders.isEmpty && visibleNotes.isEmpty)
    }

    private func exitSelectionMode() {
        withAnimation(.snappy) {
            isSelecting = false
            selectedNoteIDs.removeAll()
            selectedFolderIDs.removeAll()
        }
    }

    private func toggleNoteSelection(_ id: UUID) {
        if selectedNoteIDs.contains(id) {
            selectedNoteIDs.remove(id)
        } else {
            selectedNoteIDs.insert(id)
        }
    }

    private func toggleFolderSelection(_ id: UUID) {
        if selectedFolderIDs.contains(id) {
            selectedFolderIDs.remove(id)
        } else {
            selectedFolderIDs.insert(id)
        }
    }

    private func toggleSelectAllVisible() {
        let allNotes = Set(visibleNotes.map(\.id))
        let allFolders = Set(visibleFolders.map(\.id))
        if selectedNoteIDs == allNotes && selectedFolderIDs == allFolders {
            selectedNoteIDs.removeAll()
            selectedFolderIDs.removeAll()
        } else {
            selectedNoteIDs = allNotes
            selectedFolderIDs = allFolders
        }
    }

    private var activeTab: LibrarySidebarTab {
        switch sidebarSelection {
        case .tab(let tab): return tab
        case .folder, .none: return .documents
        }
    }

    private var currentFolderID: UUID? {
        get {
            if case .folder(let id) = sidebarSelection { return id }
            return nil
        }
    }

    private func setCurrentFolder(_ id: UUID?, animatedWithFlap: Bool = false) {
        withAnimation(.easeOut(duration: 0.22)) {
            sidebarSelection = id.map { .folder($0) } ?? .tab(.documents)
        }
        openingFolderID = nil
    }

    private func moveNoteFromDrop(_ noteID: UUID, toFolder folderID: UUID?) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
            store.moveNote(noteID, to: folderID)
        }
        draggingNoteID = nil
        dropTargetFolderID = nil
        dropTargetRoot = false
        dropTargetFavorites = false
    }

    private func pinNoteFromDrop(_ noteID: UUID) {
        if let note = store.notes.first(where: { $0.id == noteID }), !note.isPinned {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                store.togglePin(noteID)
            }
        }
        draggingNoteID = nil
        dropTargetFolderID = nil
        dropTargetRoot = false
        dropTargetFavorites = false
    }

    private func makeFolderDropDelegate(folderID: UUID?) -> LibraryNoteDropDelegate {
        LibraryNoteDropDelegate(
            hasActiveDrag: { draggingNoteID != nil },
            onTargetChanged: { targeted in
                if let fid = folderID {
                    if targeted {
                        dropTargetFolderID = fid
                    } else if dropTargetFolderID == fid {
                        dropTargetFolderID = nil
                    }
                } else {
                    dropTargetRoot = targeted
                }
            },
            onPerform: { providers in
                if let id = draggingNoteID {
                    moveNoteFromDrop(id, toFolder: folderID)
                    return true
                }
                return handleNoteDrop(providers, toFolder: folderID)
            }
        )
    }

    private func makePinDropDelegate() -> LibraryNoteDropDelegate {
        LibraryNoteDropDelegate(
            hasActiveDrag: { draggingNoteID != nil },
            onTargetChanged: { targeted in
                dropTargetFavorites = targeted
            },
            onPerform: { providers in
                if let id = draggingNoteID {
                    pinNoteFromDrop(id)
                    return true
                }
                return handlePinDrop(providers)
            }
        )
    }

    private func canMergeDrag(target: NoteItem) -> Bool {
        guard target.isBinder || (target.isStandaloneLooseLeaf == true && !target.hasPDF && target.returnNoteID == nil) else {
            return false
        }
        guard let draggedID = draggingNoteID else {
            return false
        }
        guard draggedID != target.id else {
            return false
        }
        guard let dragged = store.notes.first(where: { $0.id == draggedID }) else { return false }
        return !dragged.isBinder && dragged.isStandaloneLooseLeaf == true && !dragged.hasPDF && dragged.returnNoteID == nil
    }

    private func handleNoteMergeDrop(providers: [NSItemProvider], target: NoteItem) -> Bool {
        func applyMerge(_ draggedID: UUID) {
            guard draggedID != target.id,
                  let dragged = store.notes.first(where: { $0.id == draggedID }),
                  !dragged.isBinder, dragged.isStandaloneLooseLeaf == true, !dragged.hasPDF, dragged.returnNoteID == nil else { return }
            withAnimation(.easeOut(duration: 0.22)) {
                if target.isBinder {
                    store.attachSheets([draggedID], to: target.id)
                } else if target.isStandaloneLooseLeaf == true && !target.hasPDF && target.returnNoteID == nil {
                    _ = store.createBinder(
                        sheetIDs: [target.id, draggedID],
                        folderID: target.folderID ?? currentFolderID
                    )
                }
            }
        }
        if let id = draggingNoteID {
            applyMerge(id)
            return true
        }
        if let provider = providers.first(where: { $0.canLoadObject(ofClass: NSString.self) }) {
            provider.loadObject(ofClass: NSString.self) { object, _ in
                guard let raw = object as? String,
                      let id = UUID(uuidString: raw.trimmingCharacters(in: .whitespacesAndNewlines)) else { return }
                DispatchQueue.main.async {
                    applyMerge(id)
                }
            }
            return true
        }
        if let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) }) {
            provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { item, _ in
                let str: String? = (item as? String) ?? (item as? Data).flatMap { String(data: $0, encoding: .utf8) }
                guard let s = str?.trimmingCharacters(in: .whitespacesAndNewlines),
                      let id = UUID(uuidString: s) else { return }
                DispatchQueue.main.async {
                    applyMerge(id)
                }
            }
            return true
        }
        return false
    }

    private func makeNoteMergeDropDelegate(target: NoteItem) -> LibraryNoteDropDelegate {
        let acceptsTarget = target.isBinder || (target.isStandaloneLooseLeaf == true && !target.hasPDF && target.returnNoteID == nil)
        guard acceptsTarget else { return LibraryNoteDropDelegate.noop }
        return LibraryNoteDropDelegate(
            hasActiveDrag: { canMergeDrag(target: target) },
            strictActiveDragOnly: true,
            onTargetChanged: { targeted in
                withAnimation(.easeInOut(duration: 0.14)) {
                    if targeted && canMergeDrag(target: target) {
                        dropTargetNoteID = target.id
                    } else if dropTargetNoteID == target.id {
                        dropTargetNoteID = nil
                    }
                }
            },
            onPerform: { providers in
                let handled = handleNoteMergeDrop(providers: providers, target: target)
                dropTargetNoteID = nil
                draggingNoteID = nil
                return handled
            }
        )
    }

    private func handleNoteDrop(_ providers: [NSItemProvider], toFolder folderID: UUID?) -> Bool {
        if let provider = providers.first(where: { $0.canLoadObject(ofClass: NSString.self) }) {
            provider.loadObject(ofClass: NSString.self) { object, _ in
                guard let idStr = object as? String,
                      let noteID = UUID(uuidString: idStr) else { return }
                DispatchQueue.main.async {
                    moveNoteFromDrop(noteID, toFolder: folderID)
                }
            }
            return true
        }
        if let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) }) {
            provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { item, _ in
                let str: String? = (item as? String) ?? (item as? Data).flatMap { String(data: $0, encoding: .utf8) }
                guard let s = str?.trimmingCharacters(in: .whitespacesAndNewlines),
                      let noteID = UUID(uuidString: s) else { return }
                DispatchQueue.main.async {
                    moveNoteFromDrop(noteID, toFolder: folderID)
                }
            }
            return true
        }
        return false
    }

    private func handlePinDrop(_ providers: [NSItemProvider]) -> Bool {
        if let provider = providers.first(where: { $0.canLoadObject(ofClass: NSString.self) }) {
            provider.loadObject(ofClass: NSString.self) { object, _ in
                guard let idStr = object as? String,
                      let noteID = UUID(uuidString: idStr) else { return }
                DispatchQueue.main.async {
                    pinNoteFromDrop(noteID)
                }
            }
            return true
        }
        return false
    }

    private var currentFolder: NoteFolder? {
        guard let fid = currentFolderID else { return nil }
        return store.folders.first(where: { $0.id == fid })
    }

    private var undoneEntries: [(note: NoteItem, item: AssignmentItem, doneCount: Int, totalCount: Int)] {
        store.undoneAssignments()
    }

    private var looseLeafCountAll: Int {
        let bundled = store.sheetIDsInBinders
        return store.notes.filter {
            $0.returnNoteID == nil && !bundled.contains($0.id) && ($0.isStandaloneLooseLeaf == true || $0.isBinder)
        }.count
    }

    private var favoriteCount: Int {
        let bundled = store.sheetIDsInBinders
        return store.notes.filter {
            $0.returnNoteID == nil && !bundled.contains($0.id) && $0.isPinned
        }.count
    }

    private var pageTitle: String {
        if let folder = currentFolder {
            return folder.name
        }
        return activeTab.title
    }

    private var visibleFolders: [NoteFolder] {
        guard activeTab == .documents, currentFolderID == nil else { return [] }
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let base = q.isEmpty ? store.folders : store.folders.filter { $0.name.lowercased().contains(q) }
        return base.sorted { lhs, rhs in
            switch sortOrder {
            case .updated: return lhs.updatedAt > rhs.updatedAt
            case .created: return lhs.createdAt > rhs.createdAt
            case .title: return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
        }
    }

    private var visibleNotes: [NoteItem] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let bundled = store.sheetIDsInBinders

        var list = store.notes.filter { note in
            // バインダー内にまとめたシートは、バインダーを開いてからのみ表示する
            if bundled.contains(note.id) { return false }

            switch activeTab {
            case .documents:
                if note.returnNoteID != nil { return false }
                if let fid = currentFolderID, q.isEmpty {
                    guard note.folderID == fid else { return false }
                } else if currentFolderID == nil && q.isEmpty {
                    guard note.folderID == nil || !store.folders.contains(where: { $0.id == note.folderID }) else {
                        return false
                    }
                }
            case .favorites:
                if note.returnNoteID != nil || !note.isPinned { return false }
            case .pdfs:
                if !note.hasPDF { return false }
            case .looseLeaf:
                // ノート内作成ルーズリーフは除外し、単体ルーズリーフとバインダーを表示する
                if note.returnNoteID != nil { return false }
                if !(note.isStandaloneLooseLeaf == true || note.isBinder) { return false }
            case .assignments, .whiteboard:
                return false
            }

            if !q.isEmpty {
                let hay = [note.title, note.pdfTitle ?? "", store.folderName(for: note.folderID) ?? ""]
                    .joined(separator: " ")
                    .lowercased()
                if !hay.contains(q) { return false }
            }
            return true
        }

        list.sort { lhs, rhs in
            if lhs.isPinned != rhs.isPinned {
                return lhs.isPinned && !rhs.isPinned
            }
            switch sortOrder {
            case .updated: return lhs.updatedAt > rhs.updatedAt
            case .created: return lhs.createdAt > rhs.createdAt
            case .title: return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
        }
        return list
    }

    private var shelfBackground: Color {
        effectiveIsDark
            ? Color(red: 0.106, green: 0.114, blue: 0.137)
            : Color(red: 0.953, green: 0.961, blue: 0.973)
    }

    private var shelfCardBackground: Color {
        effectiveIsDark
            ? Color(red: 0.153, green: 0.165, blue: 0.196)
            : Color.white
    }

    private var gridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 108, maximum: 126), spacing: 26, alignment: .top)]
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            List(selection: $sidebarSelection) {
                Section {
                    ForEach(LibrarySidebarTab.allCases) { tab in
                        let isTabDropTarget = (tab == .documents && dropTargetRoot) || (tab == .favorites && dropTargetFavorites)
                        Label(tab.title, systemImage: tab.symbolName)
                            .badge(badgeValue(for: tab))
                            .padding(.vertical, isTabDropTarget ? 2 : 0)
                            .listRowBackground(
                                isTabDropTarget ? Color.accentColor.opacity(0.18) : nil
                            )
                            .tag(LibrarySidebarSelection.tab(tab))
                            .contentShape(Rectangle())
                            .onDrop(
                                of: [.plainText, .text],
                                delegate: tab == .documents
                                    ? makeFolderDropDelegate(folderID: nil)
                                    : (tab == .favorites ? makePinDropDelegate() : LibraryNoteDropDelegate.noop)
                            )
                    }
                }

                if !store.folders.isEmpty {
                    Section("フォルダ") {
                        ForEach(store.folders) { folder in
                            let isTargeted = dropTargetFolderID == folder.id
                            Label {
                                Text(folder.name)
                            } icon: {
                                Image(systemName: isTargeted ? "folder.fill.badge.plus" : "folder.fill")
                                    .foregroundColor(Color(hex: folder.colorHex))
                            }
                            .badge(store.noteCount(in: folder.id))
                            .listRowBackground(
                                isTargeted ? Color(hex: folder.colorHex).opacity(0.20) : nil
                            )
                            .tag(LibrarySidebarSelection.folder(folder.id))
                            .contentShape(Rectangle())
                            .onDrop(
                                of: [.plainText, .text],
                                delegate: makeFolderDropDelegate(folderID: folder.id)
                            )
                        }
                    }
                }

                Section {
                    Button {
                        onOpenWebOnly()
                    } label: {
                        Label("教材だけ開く", systemImage: "safari")
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationBarTitleDisplayMode(.inline)
        } detail: {
            NavigationStack {
                detailContent
                    .navigationTitle(activeTab == .whiteboard ? "ホワイトボード" : pageTitle)
                    .navigationBarTitleDisplayMode(activeTab == .whiteboard ? .inline : .large)
                    .modifier(OptionalSearchableModifier(
                        isEnabled: activeTab != .assignments && activeTab != .whiteboard,
                        text: $searchText,
                        prompt: "タイトル・PDF名で検索"
                    ))
                    .toolbar {
                        if currentFolder != nil && activeTab == .documents {
                            ToolbarItem(placement: .topBarLeading) {
                                Button {
                                    setCurrentFolder(nil)
                                } label: {
                                    Label("書類", systemImage: "chevron.left")
                                }
                                .tint(dropTargetRoot ? .accentColor : nil)
                                .onDrop(
                                    of: [.plainText, .text],
                                    delegate: makeFolderDropDelegate(folderID: nil)
                                )
                            }
                        }

                        if activeTab == .whiteboard {
                            ToolbarItemGroup(placement: .primaryAction) {
                                Button {
                                    whiteboardController.undo()
                                } label: {
                                    Label("戻す", systemImage: "arrow.uturn.backward")
                                }
                                .disabled(!whiteboardController.canUndo)

                                Button {
                                    whiteboardController.redo()
                                } label: {
                                    Label("やり直す", systemImage: "arrow.uturn.forward")
                                }
                                .disabled(!whiteboardController.canRedo)

                                Menu {
                                    ForEach(PaperStyle.allCases) { style in
                                        Button {
                                            whiteboardPaperStyle = style
                                        } label: {
                                            if whiteboardPaperStyle == style {
                                                Label(style.title, systemImage: "checkmark")
                                            } else {
                                                Text(style.title)
                                            }
                                        }
                                    }
                                    Divider()
                                    Toggle(isOn: $whiteboardFingerDraw) {
                                        Label("指でも描画", systemImage: "hand.draw")
                                    }
                                } label: {
                                    Label("用紙", systemImage: "doc.plaintext")
                                }

                                Button(role: .destructive) {
                                    whiteboardController.clear()
                                } label: {
                                    Label("全消去", systemImage: "trash")
                                }
                                .disabled(!whiteboardController.hasContent)
                            }
                        } else if activeTab != .assignments {
                            ToolbarItemGroup(placement: .primaryAction) {
                                if canSelectItems || isSelecting {
                                    Button {
                                        if isSelecting {
                                            exitSelectionMode()
                                        } else {
                                            withAnimation(.snappy) {
                                                isSelecting = true
                                                selectedNoteIDs.removeAll()
                                                selectedFolderIDs.removeAll()
                                            }
                                        }
                                    } label: {
                                        Text(isSelecting ? "完了" : "選択")
                                            .fontWeight(isSelecting ? .semibold : .regular)
                                    }
                                }

                                if !isSelecting {
                                    Menu {
                                    ForEach(LibrarySortOrder.allCases) { order in
                                        Button {
                                            sortOrder = order
                                        } label: {
                                            if sortOrder == order {
                                                Label(order.label, systemImage: "checkmark")
                                            } else {
                                                Label(order.label, systemImage: order.symbolName)
                                            }
                                        }
                                    }
                                } label: {
                                    Label("並び替え", systemImage: "arrow.up.arrow.down")
                                }

                                Button {
                                    withAnimation(.snappy) {
                                        isListMode.toggle()
                                    }
                                } label: {
                                    Label(
                                        isListMode ? "グリッド表示" : "リスト表示",
                                        systemImage: isListMode ? "square.grid.2x2" : "list.bullet"
                                    )
                                }

                                if activeTab != .favorites {
                                    Menu {
                                        addMenuContent
                                    } label: {
                                        Label("新規", systemImage: "plus")
                                    }
                                }
                                }
                            }
                        }

                        ToolbarItemGroup(placement: .secondaryAction) {
                            if activeTab == .whiteboard {
                                Button {
                                    saveWhiteboardAsLooseLeaf()
                                } label: {
                                    Label("ルーズリーフとして保存", systemImage: "square.and.arrow.down")
                                }
                                .disabled(!whiteboardController.hasContent)
                                Divider()
                            } else if activeTab != .assignments {
                                Button {
                                    showPackageImporter = true
                                } label: {
                                    Label("独自ファイルを読み込む (.svpkg)", systemImage: "square.and.arrow.down")
                                }
                                Button {
                                    onOpenWebOnly()
                                } label: {
                                    Label("教材だけ開く", systemImage: "safari")
                                }
                            }
                            Button {
                                onOpenSettings()
                            } label: {
                                Label("設定", systemImage: "gearshape")
                            }
                        }
                    }
            }
        }
        .navigationSplitViewStyle(.balanced)
        .onChange(of: sidebarSelection) { newSelection in
            if case .tab(.whiteboard) = newSelection {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.88)) {
                    columnVisibility = .detailOnly
                }
            }
        }
        .onChange(of: store.folders) { folders in
            if let fid = currentFolderID, !folders.contains(where: { $0.id == fid }) {
                setCurrentFolder(nil)
            }
        }
        .sheet(isPresented: $showNewLooseLeafSheet) {
            NavigationStack {
                Form {
                    Section("タイトル（任意）") {
                        TextField("例: 計算用紙 / テスト演習", text: $newLooseLeafTitle)
                    }
                    Section {
                        Picker("用紙サイズ", selection: $newLooseLeafSize) {
                            ForEach(LooseLeafPaperSize.allCases) { sz in
                                Text(sz.title).tag(sz)
                            }
                        }
                        .pickerStyle(.segmented)
                        Text(newLooseLeafSize.dimensionText)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } header: {
                        Text("サイズ制限")
                    } footer: {
                        Text(newLooseLeafSize == .unlimited
                            ? "通常のノートと同じく、縦方向へ自由に書き広げられます。"
                            : "\(newLooseLeafSize.title)（\(newLooseLeafLandscape ? "横" : "縦")）の用紙枠内だけに描けるように固定されます。")
                    }
                    if newLooseLeafSize != .unlimited {
                        Section("向き") {
                            Picker("向き", selection: $newLooseLeafLandscape) {
                                Text("縦").tag(false)
                                Text("横").tag(true)
                            }
                            .pickerStyle(.segmented)
                        }
                    }
                    Section("罫線") {
                        Picker("罫線", selection: $newLooseLeafStyle) {
                            ForEach(PaperStyle.allCases) { style in
                                Text(style.title).tag(style)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                }
                .navigationTitle("新しいルーズリーフ")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("キャンセル") {
                            showNewLooseLeafSheet = false
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("作成") {
                            let id = store.addLooseLeaf(
                                title: newLooseLeafTitle,
                                paperStyle: newLooseLeafStyle,
                                paperSize: newLooseLeafSize,
                                isLandscape: newLooseLeafLandscape,
                                folderID: currentFolderID
                            )
                            showNewLooseLeafSheet = false
                            onOpenNote(id)
                        }
                    }
                }
            }
            .presentationDetents([.medium])
        }
        .fileImporter(
            isPresented: $showPDFImporter,
            allowedContentTypes: [.pdf],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                let (noteID, err) = store.addNoteWithPDF(from: url, folderID: currentFolderID)
                if let err = err {
                    pdfImportError = err
                } else if let noteID = noteID {
                    onOpenNote(noteID)
                }
            case .failure(let error):
                pdfImportError = error.localizedDescription
            }
        }
        .fileImporter(
            isPresented: $showPackageImporter,
            allowedContentTypes: [.data, .zip],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                do {
                    let summary = try store.importPackage(from: url, defaultFolderID: currentFolderID)
                    packageAlertTitle = "読み込み完了"
                    packageAlertMessage = "\(summary.kind.displayName)「\(summary.title)」を読み込みました（\(summary.noteCount) 件）。"
                } catch {
                    packageAlertTitle = "読み込みエラー"
                    packageAlertMessage = error.localizedDescription
                }
            case .failure(let error):
                packageAlertTitle = "読み込みエラー"
                packageAlertMessage = error.localizedDescription
            }
        }
        .sheet(isPresented: $showShareSheet) {
            if !shareItems.isEmpty {
                ShareActivityView(items: shareItems)
            }
        }
        .alert(packageAlertTitle, isPresented: Binding(
            get: { packageAlertMessage != nil },
            set: { if !$0 { packageAlertMessage = nil } }
        )) {
            Button("OK", role: .cancel) { packageAlertMessage = nil }
        } message: {
            Text(packageAlertMessage ?? "")
        }
        .alert("ルーズリーフとして保存しました", isPresented: Binding(
            get: { savedWhiteboardNoteID != nil },
            set: { if !$0 { savedWhiteboardNoteID = nil } }
        )) {
            Button("そのまま続ける", role: .cancel) { savedWhiteboardNoteID = nil }
            Button("開く") {
                if let id = savedWhiteboardNoteID {
                    savedWhiteboardNoteID = nil
                    onOpenNote(id)
                }
            }
        } message: {
            Text("「書類」と「ルーズリーフ」からいつでも編集・書き出しできます。")
        }
        .alert("PDF 読み込みエラー", isPresented: Binding(
            get: { pdfImportError != nil },
            set: { if !$0 { pdfImportError = nil } }
        )) {
            Button("OK", role: .cancel) { pdfImportError = nil }
        } message: {
            Text(pdfImportError ?? "")
        }
        .alert("新規フォルダ", isPresented: $showNewFolderAlert) {
            TextField("フォルダ名（例: 数学I・A）", text: $newFolderName)
            Button("キャンセル", role: .cancel) { newFolderName = "" }
            Button("作成") {
                _ = store.addFolder(name: newFolderName, colorHex: newFolderColorHex)
                newFolderName = ""
            }
        } message: {
            Text("PDF やノートを教科・単元ごとに整理できます。")
        }
        .alert("フォルダ名を変更", isPresented: Binding(
            get: { renameFolderTarget != nil },
            set: { if !$0 { renameFolderTarget = nil } }
        )) {
            TextField("フォルダ名", text: $renameFolderText)
            Button("キャンセル", role: .cancel) { renameFolderTarget = nil }
            Button("変更") {
                if let target = renameFolderTarget {
                    store.renameFolder(target.id, to: renameFolderText)
                }
                renameFolderTarget = nil
            }
        }
        .confirmationDialog(
            "フォルダを削除しますか？",
            isPresented: Binding(
                get: { deleteFolderTarget != nil },
                set: { if !$0 { deleteFolderTarget = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("フォルダだけ削除（中のノートは残す）", role: .destructive) {
                if let target = deleteFolderTarget {
                    if currentFolderID == target.id { setCurrentFolder(nil) }
                    store.deleteFolder(target.id)
                }
                deleteFolderTarget = nil
            }
            Button("キャンセル", role: .cancel) { deleteFolderTarget = nil }
        } message: {
            Text(deleteFolderTarget.map { "「\($0.name)」を削除します。中のノートや PDF は書類ルートへ戻ります。" } ?? "")
        }
        .alert("タイトルを変更", isPresented: Binding(
            get: { renameNoteTarget != nil },
            set: { if !$0 { renameNoteTarget = nil } }
        )) {
            TextField("タイトル", text: $renameNoteText)
            Button("キャンセル", role: .cancel) { renameNoteTarget = nil }
            Button("変更") {
                if let target = renameNoteTarget {
                    store.rename(target.id, to: renameNoteText)
                }
                renameNoteTarget = nil
            }
        }
        .alert("新しいバインダー", isPresented: $showNewBinderAlert) {
            TextField("バインダー名（例: 数II 計算まとめ）", text: $newBinderTitle)
            Button("キャンセル", role: .cancel) {
                newBinderTitle = ""
                pendingBinderSheetIDs.removeAll()
            }
            Button("作成") {
                let ids = pendingBinderSheetIDs
                let binderID = store.createBinder(
                    title: newBinderTitle,
                    sheetIDs: ids,
                    folderID: currentFolderID
                )
                newBinderTitle = ""
                pendingBinderSheetIDs.removeAll()
                exitSelectionMode()
                if !ids.isEmpty {
                    onOpenNote(binderID)
                }
            }
        } message: {
            Text("\(pendingBinderSheetIDs.count) 枚のルーズリーフを 1 つのバインダーにまとめます（元の書き込みはそのまま保持されます）。")
        }
        .confirmationDialog(
            "選択した項目を削除しますか？",
            isPresented: $showBulkDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("まとめて削除（\(selectedTotalCount) 件）", role: .destructive) {
                if !selectedNoteIDs.isEmpty {
                    store.deleteNotes(selectedNoteIDs)
                }
                if !selectedFolderIDs.isEmpty {
                    store.deleteFolders(selectedFolderIDs)
                }
                exitSelectionMode()
            }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("書類 \(selectedNoteIDs.count) 件とフォルダ \(selectedFolderIDs.count) 件を削除します。フォルダ内の未選択ノートは書類ルートに残ります。")
        }
        .onChange(of: sidebarSelection) { _ in
            if isSelecting {
                exitSelectionMode()
            }
        }
        .safeAreaInset(edge: .bottom) {
            if isSelecting && activeTab != .whiteboard && activeTab != .assignments {
                bulkSelectionBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .confirmationDialog(
            "削除しますか？",
            isPresented: Binding(
                get: { deleteNoteTarget != nil },
                set: { if !$0 { deleteNoteTarget = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("削除", role: .destructive) {
                if let target = deleteNoteTarget {
                    store.deleteNote(target.id)
                }
                deleteNoteTarget = nil
            }
            Button("キャンセル", role: .cancel) { deleteNoteTarget = nil }
        } message: {
            Text(deleteNoteTarget.map { "「\($0.title)」の書き込みと PDF を端末から削除します。" } ?? "")
        }
    }

    private var nextFolderColorHex: String {
        let palette = NoteFolder.palette
        guard !palette.isEmpty else { return "#3B82F6" }
        return palette[store.folders.count % palette.count].hex
    }

    @ViewBuilder
    private var addMenuContent: some View {
        if activeTab == .looseLeaf {
            Button {
                newLooseLeafTitle = ""
                newLooseLeafStyle = .grid
                newLooseLeafSize = .a4
                newLooseLeafLandscape = false
                showNewLooseLeafSheet = true
            } label: {
                Label("新しいルーズリーフ…", systemImage: "note.text.badge.plus")
            }
            Divider()
            Button {
                showPackageImporter = true
            } label: {
                Label("独自ファイルを読み込む (.svpkg)…", systemImage: "square.and.arrow.down")
            }
        } else if activeTab == .pdfs {
            Button {
                showPDFImporter = true
            } label: {
                Label("PDF を読み込む…", systemImage: "doc.badge.plus")
            }
        } else {
            Section("新しいノート") {
                Button {
                    let id = store.addNote(paperStyle: .grid, folderID: currentFolderID)
                    onOpenNote(id)
                } label: {
                    Label("ノート（方眼）", systemImage: "grid")
                }
                Button {
                    let id = store.addNote(paperStyle: .dots, folderID: currentFolderID)
                    onOpenNote(id)
                } label: {
                    Label("ノート（ドット）", systemImage: "circle.grid.2x2")
                }
                Button {
                    let id = store.addNote(paperStyle: .plain, folderID: currentFolderID)
                    onOpenNote(id)
                } label: {
                    Label("ノート（無地）", systemImage: "doc")
                }
            }
            Button {
                newLooseLeafTitle = ""
                newLooseLeafStyle = .grid
                newLooseLeafSize = .a4
                newLooseLeafLandscape = false
                showNewLooseLeafSheet = true
            } label: {
                Label("新しいルーズリーフ…", systemImage: "note.text.badge.plus")
            }
            Divider()
            Button {
                showPDFImporter = true
            } label: {
                Label("PDF を読み込む…", systemImage: "doc.badge.plus")
            }
            Button {
                showPackageImporter = true
            } label: {
                Label("独自ファイルを読み込む (.svpkg)…", systemImage: "square.and.arrow.down")
            }
            if activeTab == .documents && currentFolderID == nil {
                Button {
                    newFolderName = ""
                    newFolderColorHex = nextFolderColorHex
                    showNewFolderAlert = true
                } label: {
                    Label("新規フォルダ", systemImage: "folder.badge.plus")
                }
            }
        }
    }

    private func saveWhiteboardAsLooseLeaf() {
        let drawing = PKDrawing(strokes: whiteboardController.drawing.strokes)
        guard !drawing.strokes.isEmpty else { return }
        let fmt = DateFormatter()
        fmt.dateFormat = "M/d HH:mm"
        let title = "ホワイトボード \(fmt.string(from: Date()))"
        let id = store.addLooseLeaf(
            title: title,
            paperStyle: whiteboardPaperStyle,
            paperSize: .unlimited,
            isLandscape: false,
            folderID: currentFolderID
        )
        store.setSplitDrawing(drawing, for: id)
        store.flush()
        store.invalidateThumbnail(for: id)
        savedWhiteboardNoteID = id
    }

    private func shareExportedURL(_ url: URL?, failureMessage: String) {
        guard let url = url else {
            packageAlertTitle = "書き出しエラー"
            packageAlertMessage = failureMessage
            return
        }
        shareItems = [url]
        showShareSheet = true
    }

    private var pdfCountAll: Int {
        store.notes.filter { $0.hasPDF }.count
    }

    private func badgeValue(for tab: LibrarySidebarTab) -> Int {
        switch tab {
        case .assignments: return undoneEntries.count
        case .favorites: return favoriteCount
        case .pdfs: return pdfCountAll
        case .looseLeaf: return looseLeafCountAll
        default: return 0
        }
    }

    // MARK: 右詳細ペイン

    @ViewBuilder
    private var detailContent: some View {
        if activeTab == .whiteboard {
            EphemeralWhiteboardView(
                controller: whiteboardController,
                paperStyle: whiteboardPaperStyle,
                allowFingerDrawing: whiteboardFingerDraw,
                isDark: effectiveIsDark
            )
        } else if activeTab == .assignments {
            ScrollView {
                fullAssignmentsList
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                    .padding(.bottom, 40)
            }
            .background(shelfBackground)
        } else if isListMode && !(visibleFolders.isEmpty && visibleNotes.isEmpty) {
            nativeDocumentsList
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if activeTab == .documents && currentFolderID != nil {
                        parentFolderDropBanner
                    }

                    if activeTab == .documents && currentFolderID == nil && searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        undoneAssignmentsStrip
                    }

                    if visibleFolders.isEmpty && visibleNotes.isEmpty {
                        emptyDocumentsState
                    } else {
                        documentsGridView
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 40)
            }
            .id(currentFolderID?.uuidString ?? activeTab.rawValue)
            .transition(.opacity.combined(with: .offset(y: 16)))
            .background(shelfBackground)
        }
    }

    // MARK: フォルダ内からルートへ戻すドロップ領域

    private var parentFolderDropBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: dropTargetRoot ? "arrow.up.folder.fill" : "arrow.up.to.line")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(dropTargetRoot ? .white : .secondary)
            Text(dropTargetRoot ? "ここで離すと「書類（ルート）」へ移動します" : "「書類（ルート）」へ戻すにはここへドロップ")
                .font(.subheadline.weight(dropTargetRoot ? .semibold : .regular))
                .foregroundColor(dropTargetRoot ? .white : .secondary)
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(dropTargetRoot ? Color.accentColor : Color(uiColor: .secondarySystemFill).opacity(0.65))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    dropTargetRoot ? Color.accentColor : Color.secondary.opacity(0.28),
                    style: StrokeStyle(lineWidth: dropTargetRoot ? 2 : 1, dash: dropTargetRoot ? [] : [5, 4])
                )
        )
        .contentShape(Rectangle())
        .onDrop(
            of: [.plainText, .text],
            delegate: makeFolderDropDelegate(folderID: nil)
        )
        .animation(.easeOut(duration: 0.16), value: dropTargetRoot)
    }

    // MARK: 未完了の課題ストリップ（書類ルート最上部）

    @ViewBuilder
    private var undoneAssignmentsStrip: some View {
        let undone = undoneEntries
        if !undone.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text("未完了の問題")
                        .font(.headline)
                    Text("残り \(undone.count) 問")
                        .font(.caption.weight(.bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Color.orange, in: Capsule())

                    Spacer()

                    if undone.count > 4 {
                        Button("すべて見る") {
                            sidebarSelection = .tab(.assignments)
                        }
                        .font(.subheadline)
                    }

                    if let first = undone.first {
                        Button {
                            onOpenAssignment(first.note.id, first.item)
                        } label: {
                            Label("続きから", systemImage: "play.fill")
                                .font(.caption.weight(.bold))
                        }
                        .svpGlassProminentButton(tint: .accentColor)
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(Array(undone.prefix(12)), id: \.item.id) { entry in
                            undoneAssignmentCard(entry, cardWidth: 218)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            .padding(16)
            .background(
                Color(uiColor: .secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color(uiColor: .separator).opacity(0.28), lineWidth: 0.5)
            )
        }
    }

    // MARK: 未完了の課題フル一覧

    private var fullAssignmentsList: some View {
        let undone = undoneEntries
        return Group {
            if undone.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: store.hasAnyAssignments ? "checkmark.seal.fill" : "checklist")
                        .font(.system(size: 46, weight: .light))
                        .foregroundColor(store.hasAnyAssignments ? .green : .secondary)
                    Text(store.hasAnyAssignments ? "すべての課題を完了しました" : "まだ抽出された課題がありません")
                        .font(.headline)
                    Text(store.hasAnyAssignments ? "お疲れさまでした。" : "PDF を開いて下部の「課題」から問題番号を抽出できます。")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 80)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    if let first = undone.first {
                        HStack {
                            Text("残り \(undone.count) 問")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            Spacer()
                            Button {
                                onOpenAssignment(first.note.id, first.item)
                            } label: {
                                Label("最初の未完了から解く", systemImage: "play.fill")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .svpGlassProminentButton(tint: .accentColor)
                        }
                    }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 224, maximum: 320), spacing: 14, alignment: .top)], spacing: 14) {
                        ForEach(undone, id: \.item.id) { entry in
                            undoneAssignmentCard(entry, cardWidth: nil)
                        }
                    }
                }
            }
        }
    }

    private func undoneAssignmentCard(
        _ entry: (note: NoteItem, item: AssignmentItem, doneCount: Int, totalCount: Int),
        cardWidth: CGFloat?
    ) -> some View {
        let item = entry.item
        let note = entry.note
        let badgeColor = AssignmentMatcher.kindBadgeColor(forKind: item.kindPart)
        let leaf = store.scratchpad(for: note.id, assignmentItemID: item.id)
        let hasWork = leaf.map { store.hasStrokes(for: $0.id) } ?? false
        let progress = entry.totalCount > 0 ? Double(entry.doneCount) / Double(entry.totalCount) : 0

        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Text(item.kindPart.isEmpty ? "問題" : item.kindPart)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(badgeColor, in: Capsule())

                Spacer(minLength: 4)

                Button {
                    withAnimation {
                        store.toggleAssignmentDone(item.id, for: note.id)
                    }
                } label: {
                    Image(systemName: "circle")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(item.label) を完了にする")
            }

            Button {
                onOpenAssignment(note.id, item)
            } label: {
                VStack(alignment: .leading, spacing: 5) {
                    Text(item.label)
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.primary)
                        .lineLimit(1)

                    if let topic = item.topic, !topic.isEmpty {
                        Text(topic)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, minHeight: 28, alignment: .topLeading)
                    } else {
                        Text("P\(item.pdfPageIndex + 1) · タップで解く")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, minHeight: 28, alignment: .topLeading)
                    }

                    HStack(spacing: 5) {
                        Text(note.title)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        if leaf != nil {
                            HStack(spacing: 2) {
                                Image(systemName: hasWork ? "pencil.line" : "note.text")
                                    .font(.system(size: 8.5, weight: .bold))
                                Text(hasWork ? "途中" : "リーフ")
                                    .font(.system(size: 8.5, weight: .bold))
                            }
                            .foregroundColor(.teal)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Color.teal.opacity(0.15), in: Capsule())
                        }
                    }

                    ProgressView(value: progress)
                        .tint(.accentColor)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .frame(width: cardWidth, alignment: .leading)
        .frame(maxWidth: cardWidth == nil ? .infinity : nil, alignment: .leading)
        .background(
            shelfCardBackground,
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(effectiveIsDark ? Color.white.opacity(0.11) : Color.black.opacity(0.08), lineWidth: 0.7)
        )
    }

    private var bulkSelectionBar: some View {
        let moveableNotes = selectedNoteIDs.filter { id in
            store.notes.first(where: { $0.id == id })?.returnNoteID == nil
        }
        let bindableIDs = selectedBindableSheetIDs
        let allSelected = (selectedNoteIDs.count == visibleNotes.count && selectedFolderIDs.count == visibleFolders.count && !(visibleNotes.isEmpty && visibleFolders.isEmpty))

        return HStack(spacing: 10) {
            Button {
                toggleSelectAllVisible()
            } label: {
                Text(allSelected ? "解除" : "全選択")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.accentColor)
                    .padding(.horizontal, 10)
                    .frame(height: 36)
            }

            Text("\(selectedTotalCount) 件選択")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.primary)
                .lineLimit(1)

            Spacer(minLength: 4)

            if bindableIDs.count >= 2 {
                Button {
                    newBinderTitle = ""
                    pendingBinderSheetIDs = bindableIDs
                    showNewBinderAlert = true
                } label: {
                    Label("バインダー化", systemImage: "books.vertical.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .frame(height: 36)
                        .background(Color.teal, in: Capsule())
                }
            }

            if !moveableNotes.isEmpty {
                Menu {
                    Button {
                        store.moveNotes(moveableNotes, to: nil)
                        exitSelectionMode()
                    } label: {
                        Label("書類（ルート）", systemImage: "doc.on.doc")
                    }
                    if !store.folders.isEmpty {
                        Divider()
                        ForEach(store.folders) { folder in
                            Button {
                                store.moveNotes(moveableNotes, to: folder.id)
                                exitSelectionMode()
                            } label: {
                                Label(folder.name, systemImage: "folder")
                            }
                        }
                    }
                } label: {
                    Label("移動", systemImage: "folder")
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 10)
                        .frame(height: 36)
                }
            }

            if !selectedNoteIDs.isEmpty {
                Menu {
                    Button {
                        store.setPinned(true, for: selectedNoteIDs)
                        exitSelectionMode()
                    } label: {
                        Label("よく使う項目に追加", systemImage: "star.fill")
                    }
                    Button {
                        store.setPinned(false, for: selectedNoteIDs)
                        exitSelectionMode()
                    } label: {
                        Label("よく使う項目から外す", systemImage: "star.slash")
                    }
                } label: {
                    Image(systemName: "star")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 36, height: 36)
                }
                .accessibilityLabel("ピン留め操作")
            }

            Button(role: .destructive) {
                showBulkDeleteConfirm = true
            } label: {
                Image(systemName: "trash")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(selectedTotalCount > 0 ? .red : .secondary)
                    .frame(width: 36, height: 36)
            }
            .disabled(selectedTotalCount == 0)
            .accessibilityLabel("選択項目を削除")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .svpGlassCapsule(interactive: true)
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
    }

    // MARK: グリッド表示

    private var documentsGridView: some View {
        LazyVGrid(columns: gridColumns, spacing: 24) {
            ForEach(visibleFolders) { folder in
                folderGridItem(folder)
            }

            ForEach(visibleNotes) { note in
                documentGridItem(note)
            }
        }
    }

    private func folderGridItem(_ folder: NoteFolder) -> some View {
        let color = Color(hex: folder.colorHex)
        let count = store.noteCount(in: folder.id)
        let isTargeted = dropTargetFolderID == folder.id
        let isOpening = openingFolderID == folder.id
        let isSelected = selectedFolderIDs.contains(folder.id)
        return VStack(spacing: 10) {
            Button {
                if isSelecting {
                    toggleFolderSelection(folder.id)
                } else {
                    setCurrentFolder(folder.id, animatedWithFlap: true)
                }
            } label: {
                Color.clear
                    .aspectRatio(0.76, contentMode: .fit)
                    .overlay(alignment: .bottom) {
                        GoodNotesFolderTile(
                            color: color,
                            count: count,
                            isDark: effectiveIsDark,
                            isTargeted: isTargeted,
                            isOpening: isOpening
                        )
                        .padding(.horizontal, 2)
                        .padding(.bottom, 2)
                    }
                    .overlay(alignment: .topTrailing) {
                        if isSelecting {
                            selectionBadge(isSelected: isSelected)
                                .padding(6)
                        }
                    }
                    .opacity(isSelecting && !isSelected ? 0.72 : 1.0)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            VStack(spacing: 2) {
                Menu {
                    folderMenuContent(folder)
                } label: {
                    HStack(spacing: 3) {
                        Text(folder.name)
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(isTargeted ? color : .primary)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.secondary)
                    }
                    .frame(height: 20)
                }
                Text("\(count) 件")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .frame(height: 15)
            }
            .frame(maxWidth: .infinity)
        }
        .contentShape(Rectangle())
        .onDrop(
            of: [.plainText, .text],
            delegate: makeFolderDropDelegate(folderID: folder.id)
        )
        .contextMenu {
            folderMenuContent(folder)
        }
    }

    private func selectionBadge(isSelected: Bool) -> some View {
        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
            .font(.system(size: 22, weight: .semibold))
            .symbolRenderingMode(.palette)
            .foregroundStyle(isSelected ? Color.white : Color.white.opacity(0.95), isSelected ? Color.accentColor : Color.black.opacity(0.28))
            .shadow(color: .black.opacity(0.22), radius: 2, x: 0, y: 1)
    }

    private func documentGridItem(_ note: NoteItem) -> some View {
        let _ = store.thumbnailVersion
        let thumb = store.thumbnail(for: note, isDark: effectiveIsDark)
        let looseLeafCount = note.isScratchpad ? 0 : store.scratchpads(for: note.id).count
        let assignmentSummary: (done: Int, total: Int)? = {
            guard note.hasPDF, let items = note.pdfAssignmentItems, !items.isEmpty else { return nil }
            return (items.filter(\.isDone).count, items.count)
        }()
        let isSelected = selectedNoteIDs.contains(note.id)
        let isMergeTargeted = dropTargetNoteID == note.id

        return VStack(spacing: 10) {
            Button {
                if isSelecting {
                    toggleNoteSelection(note.id)
                } else {
                    onOpenNote(note.id)
                }
            } label: {
                NotebookCoverView(
                    note: note,
                    thumbnail: thumb,
                    isDark: effectiveIsDark,
                    hasStrokes: store.hasStrokes(for: note.id),
                    assignmentSummary: assignmentSummary,
                    looseLeafCount: looseLeafCount
                )
                .overlay {
                    if isMergeTargeted {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Color.teal, lineWidth: 3)
                            .background(Color.teal.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
                .scaleEffect(isMergeTargeted ? 1.05 : 1.0)
                .overlay(alignment: .topTrailing) {
                    if isSelecting {
                        selectionBadge(isSelected: isSelected)
                            .padding(6)
                    }
                }
                .opacity(isSelecting && !isSelected ? 0.72 : 1.0)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            VStack(spacing: 2) {
                Menu {
                    noteMenuContent(note)
                } label: {
                    HStack(spacing: 3) {
                        Text(note.title)
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.secondary)
                    }
                    .frame(height: 20)
                }

                Text(relativeDateString(note.updatedAt))
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .frame(height: 15)
            }
            .frame(maxWidth: .infinity)
        }
        .modifier(OptionalNoteDragModifier(
            isEnabled: note.returnNoteID == nil,
            noteID: note.id,
            onDragStarted: { draggingNoteID = note.id }
        ) {
            NotebookCoverView(
                note: note,
                thumbnail: thumb,
                isDark: effectiveIsDark,
                hasStrokes: store.hasStrokes(for: note.id),
                assignmentSummary: assignmentSummary,
                looseLeafCount: looseLeafCount
            )
            .frame(width: 108, height: 146)
        })
        .onDrop(
            of: [.plainText, .text],
            delegate: makeNoteMergeDropDelegate(target: note)
        )
        .contextMenu {
            noteMenuContent(note)
        }
    }

    // MARK: 標準 List 表示（スワイプ削除・ネイティブハイライト対応）

    private var nativeDocumentsList: some View {
        List {
            if activeTab == .documents && currentFolderID == nil && searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !undoneEntries.isEmpty {
                Section {
                    Button {
                        if let first = undoneEntries.first {
                            onOpenAssignment(first.note.id, first.item)
                        }
                    } label: {
                        HStack {
                            Label("未完了の問題（残り \(undoneEntries.count) 問）", systemImage: "checklist")
                                .foregroundColor(.primary)
                            Spacer()
                            Text("続きから")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.accentColor)
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }

            if !visibleFolders.isEmpty {
                Section("フォルダ") {
                    ForEach(visibleFolders) { folder in
                        let isFolderSelected = selectedFolderIDs.contains(folder.id)
                        Button {
                            if isSelecting {
                                toggleFolderSelection(folder.id)
                            } else {
                                setCurrentFolder(folder.id)
                            }
                        } label: {
                            HStack(spacing: 12) {
                                if isSelecting {
                                    Image(systemName: isFolderSelected ? "checkmark.circle.fill" : "circle")
                                        .font(.title3)
                                        .foregroundColor(isFolderSelected ? .accentColor : .secondary)
                                }
                                Image(systemName: "folder.fill")
                                    .font(.title3)
                                    .foregroundColor(Color(hex: folder.colorHex))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(folder.name)
                                        .foregroundColor(.primary)
                                    Text("\(store.noteCount(in: folder.id)) 件")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .listRowBackground(
                            dropTargetFolderID == folder.id ? Color(hex: folder.colorHex).opacity(0.18) : nil
                        )
                        .contentShape(Rectangle())
                        .onDrop(
                            of: [.plainText, .text],
                            delegate: makeFolderDropDelegate(folderID: folder.id)
                        )
                        .contextMenu {
                            folderMenuContent(folder)
                        }
                    }
                }
            }

            if !visibleNotes.isEmpty {
                Section(activeTab == .documents ? "書類" : activeTab.title) {
                    ForEach(visibleNotes) { note in
                        let _ = store.thumbnailVersion
                        let thumb = store.thumbnail(for: note, isDark: effectiveIsDark)
                        let looseLeafCount = note.isScratchpad ? 0 : store.scratchpads(for: note.id).count
                        let isNoteSelected = selectedNoteIDs.contains(note.id)
                        let parentBinder = store.binderContaining(note.id)
                        Button {
                            if isSelecting {
                                toggleNoteSelection(note.id)
                            } else {
                                onOpenNote(note.id)
                            }
                        } label: {
                            HStack(spacing: 12) {
                                if isSelecting {
                                    Image(systemName: isNoteSelected ? "checkmark.circle.fill" : "circle")
                                        .font(.title3)
                                        .foregroundColor(isNoteSelected ? .accentColor : .secondary)
                                }
                                NotebookCoverView(
                                    note: note,
                                    thumbnail: thumb,
                                    isDark: effectiveIsDark,
                                    hasStrokes: store.hasStrokes(for: note.id),
                                    assignmentSummary: nil,
                                    looseLeafCount: 0
                                )
                                .frame(width: 34, height: 45)

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 5) {
                                        Text(note.title)
                                            .font(.body)
                                            .foregroundColor(.primary)
                                            .lineLimit(1)
                                        if note.isPinned {
                                            Image(systemName: "star.fill")
                                                .font(.caption2)
                                                .foregroundColor(.yellow)
                                        }
                                    }
                                    HStack(spacing: 6) {
                                        Text(note.isBinder ? "バインダー · \(note.binderSheetIDs?.count ?? 0)枚" : (note.hasPDF ? "PDF · \(note.pdfPageCount)p" : (note.isScratchpad ? "ルーズリーフ" : note.paperStyle.title)))
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                        if let b = parentBinder {
                                            Text("· \(b.title)")
                                                .font(.caption)
                                                .foregroundColor(.teal)
                                        } else if looseLeafCount > 0 {
                                            Text("· リーフ \(looseLeafCount)")
                                                .font(.caption)
                                                .foregroundColor(.teal)
                                        }
                                        Text("· \(relativeDateString(note.updatedAt))")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                Spacer()
                            }
                        }
                        .modifier(OptionalNoteDragModifier(
                            isEnabled: note.returnNoteID == nil,
                            noteID: note.id,
                            onDragStarted: { draggingNoteID = note.id }
                        ) {
                            NotebookCoverView(
                                note: note,
                                thumbnail: thumb,
                                isDark: effectiveIsDark,
                                hasStrokes: store.hasStrokes(for: note.id),
                                assignmentSummary: nil,
                                looseLeafCount: 0
                            )
                            .frame(width: 96, height: 130)
                        })
                        .listRowBackground(
                            dropTargetNoteID == note.id ? Color.teal.opacity(0.16) : nil
                        )
                        .onDrop(
                            of: [.plainText, .text],
                            delegate: makeNoteMergeDropDelegate(target: note)
                        )
                        .contextMenu {
                            noteMenuContent(note)
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                deleteNoteTarget = note
                            } label: {
                                Label("削除", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(shelfBackground)
    }

    // MARK: 共通コンテキスト／▾メニュー

    @ViewBuilder
    private func folderMenuContent(_ folder: NoteFolder) -> some View {
        Button {
            setCurrentFolder(folder.id)
        } label: {
            Label("開く", systemImage: "folder")
        }
        Button {
            renameFolderText = folder.name
            renameFolderTarget = folder
        } label: {
            Label("名前を変更", systemImage: "pencil")
        }
        Menu {
            ForEach(NoteFolder.palette, id: \.hex) { entry in
                Button {
                    store.setFolderColor(entry.hex, for: folder.id)
                } label: {
                    HStack {
                        Text(entry.name)
                        if folder.colorHex.caseInsensitiveCompare(entry.hex) == .orderedSame {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        } label: {
            Label("色を変更", systemImage: "paintpalette")
        }
        Button {
            shareExportedURL(
                store.exportPackage(folderID: folder.id),
                failureMessage: "フォルダの独自形式書き出しに失敗しました。"
            )
        } label: {
            Label("独自形式で書き出し (.svpkg)", systemImage: "square.and.arrow.up")
        }
        Divider()
        Button(role: .destructive) {
            deleteFolderTarget = folder
        } label: {
            Label("削除", systemImage: "trash")
        }
    }

    @ViewBuilder
    private func noteMenuContent(_ note: NoteItem) -> some View {
        Button {
            onOpenNote(note.id)
        } label: {
            Label(note.isBinder ? "バインダーを開く" : "開く", systemImage: "arrow.up.forward.square")
        }
        if note.isBinder {
            Button {
                if let newID = store.addSheet(to: note.id) {
                    onOpenNote(newID)
                }
            } label: {
                Label("新しいシートを追加", systemImage: "note.text.badge.plus")
            }
            Button {
                store.ungroupBinder(note.id)
            } label: {
                Label("バインダーを解除（バラす）", systemImage: "square.stack.3d.down.right")
            }
        } else if !note.isScratchpad {
            Button {
                let leafID = store.openOrCreateScratchpad(for: note.id, paperStyle: store.preferredScratchpadPaperStyle)
                onOpenNote(leafID)
            } label: {
                Label("ルーズリーフを開く", systemImage: "note.text")
            }
        } else if let rid = note.returnNoteID, store.notes.contains(where: { $0.id == rid }) {
            Button {
                onOpenNote(rid)
            } label: {
                Label("元のノートを開く", systemImage: "doc.richtext")
            }
        }
        if !note.isBinder && !note.hasPDF {
            let binders = store.notes.filter(\.isBinder)
            if !binders.isEmpty {
                Menu {
                    ForEach(binders) { binder in
                        Button {
                            store.attachSheets([note.id], to: binder.id)
                        } label: {
                            HStack {
                                Text(binder.title)
                                if binder.binderSheetIDs?.contains(note.id) == true {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    Label("バインダーに追加", systemImage: "books.vertical")
                }
            } else {
                Button {
                    newBinderTitle = note.title
                    pendingBinderSheetIDs = [note.id]
                    showNewBinderAlert = true
                } label: {
                    Label("新規バインダーにまとめる…", systemImage: "books.vertical")
                }
            }
        }
        Button {
            store.togglePin(note.id)
        } label: {
            Label(note.isPinned ? "よく使う項目から外す" : "よく使う項目に追加", systemImage: note.isPinned ? "star.slash" : "star")
        }
        if !note.hasPDF && !note.isScratchpad {
            Menu {
                ForEach(svpCoverPalette, id: \.hex) { entry in
                    Button {
                        store.setCoverColor(entry.hex, for: note.id)
                    } label: {
                        HStack {
                            Text(entry.name)
                            if (note.coverColorHex ?? "").caseInsensitiveCompare(entry.hex) == .orderedSame {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                Label("表紙の色を変更", systemImage: "paintpalette")
            }
        }
        if !store.folders.isEmpty && note.returnNoteID == nil {
            Menu {
                Button {
                    store.moveNote(note.id, to: nil)
                } label: {
                    HStack {
                        Text("書類（ルート）")
                        if note.folderID == nil { Image(systemName: "checkmark") }
                    }
                }
                Divider()
                ForEach(store.folders) { folder in
                    Button {
                        store.moveNote(note.id, to: folder.id)
                    } label: {
                        HStack {
                            Text(folder.name)
                            if note.folderID == folder.id { Image(systemName: "checkmark") }
                        }
                    }
                }
            } label: {
                Label("フォルダへ移動", systemImage: "folder")
            }
        }
        Button {
            renameNoteText = note.title
            renameNoteTarget = note
        } label: {
            Label("名前を変更", systemImage: "pencil")
        }
        Menu {
            Button {
                let width: CGFloat = note.paperSheetPointSize()?.width ?? 595
                shareExportedURL(
                    store.exportPDF(for: note, binder: note.isBinder ? note : nil, canvasWidth: width),
                    failureMessage: "PDF の書き出しに失敗しました。"
                )
            } label: {
                Label("PDF 書き出し", systemImage: "doc.richtext")
            }
            Button {
                shareExportedURL(
                    store.exportPackage(noteID: note.id),
                    failureMessage: "独自形式の書き出しに失敗しました。"
                )
            } label: {
                Label("独自形式で書き出し (.svpkg)", systemImage: "archivebox")
            }
        } label: {
            Label("書き出し", systemImage: "square.and.arrow.up")
        }
        Divider()
        Button(role: .destructive) {
            deleteNoteTarget = note
        } label: {
            Label("削除", systemImage: "trash")
        }
    }

    // MARK: 空状態

    private var emptyDocumentsState: some View {
        VStack(spacing: 14) {
            Image(systemName: activeTab == .favorites ? "star" : (activeTab == .looseLeaf ? "note.text" : (activeTab == .pdfs ? "doc.richtext" : "book.closed")))
                .font(.system(size: 46, weight: .light))
                .foregroundColor(.secondary.opacity(0.65))
            Text(emptyTitleText)
                .font(.headline)
            Text(emptySubtitleText)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            if activeTab == .documents && searchText.isEmpty {
                HStack(spacing: 10) {
                    Button {
                        let id = store.addNote(paperStyle: .grid, folderID: currentFolderID)
                        onOpenNote(id)
                    } label: {
                        Label("新規ノート", systemImage: "plus")
                    }
                    .svpGlassProminentButton(tint: .accentColor)

                    Button {
                        showPDFImporter = true
                    } label: {
                        Label("PDF を読み込む", systemImage: "doc.badge.plus")
                    }
                    .buttonStyle(.bordered)
                }
                .padding(.top, 4)
            } else if activeTab == .pdfs && searchText.isEmpty {
                Button {
                    showPDFImporter = true
                } label: {
                    Label("PDF を読み込む", systemImage: "doc.badge.plus")
                }
                .svpGlassProminentButton(tint: .accentColor)
                .padding(.top, 4)
            } else if activeTab == .looseLeaf && searchText.isEmpty {
                Button {
                    newLooseLeafTitle = ""
                    newLooseLeafStyle = .grid
                    newLooseLeafSize = .a4
                    showNewLooseLeafSheet = true
                } label: {
                    Label("新規ルーズリーフ", systemImage: "plus")
                }
                .svpGlassProminentButton(tint: .accentColor)
                .padding(.top, 4)
            } else if !searchText.isEmpty {
                Button("検索をクリア") {
                    searchText = ""
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 80)
    }

    private var emptyTitleText: String {
        if !searchText.isEmpty {
            return "「\(searchText)」が見つかりません"
        }
        switch activeTab {
        case .favorites: return "よく使う項目がありません"
        case .pdfs: return "PDF がありません"
        case .looseLeaf: return "ルーズリーフがありません"
        case .assignments: return "未完了の問題はありません"
        case .whiteboard: return ""
        case .documents: return currentFolder != nil ? "このフォルダは空です" : "ノートがまだありません"
        }
    }

    private var emptySubtitleText: String {
        if !searchText.isEmpty {
            return "別のキーワードで試してみてください。"
        }
        switch activeTab {
        case .favorites: return "ノートの「▾」や長押しから星を付けられます。"
        case .pdfs: return "ツールバーの「+」→「PDF を読み込む…」から追加できます。"
        case .looseLeaf: return "ツールバーの「+」から単体で作れます。課題やノートの中で作ったルーズリーフは、その課題・ノートから開きます。"
        case .assignments, .whiteboard: return ""
        case .documents: return "ツールバーの「+」からノート作成や PDF 読み込みができます。"
        }
    }

    private func relativeDateString(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) {
            let fmt = DateFormatter()
            fmt.dateFormat = "今日 H:mm"
            return fmt.string(from: date)
        } else if cal.isDateInYesterday(date) {
            let fmt = DateFormatter()
            fmt.dateFormat = "昨日 H:mm"
            return fmt.string(from: date)
        } else {
            let fmt = DateFormatter()
            fmt.dateFormat = cal.isDate(date, equalTo: Date(), toGranularity: .year) ? "M/d H:mm" : "yyyy/M/d"
            return fmt.string(from: date)
        }
    }
}

// MARK: - ノート用ドラッグ修飾子＆高信頼 DropDelegate

private struct LibraryNoteDropDelegate: DropDelegate {
    let hasActiveDrag: () -> Bool
    var strictActiveDragOnly: Bool = false
    let onTargetChanged: (Bool) -> Void
    let onPerform: ([NSItemProvider]) -> Bool

    static let noop = LibraryNoteDropDelegate(
        hasActiveDrag: { false },
        strictActiveDragOnly: true,
        onTargetChanged: { _ in },
        onPerform: { _ in false }
    )

    func validateDrop(info: DropInfo) -> Bool {
        if strictActiveDragOnly {
            return hasActiveDrag()
        }
        return hasActiveDrag() || info.hasItemsConforming(to: [.plainText, .text])
    }

    func dropEntered(info: DropInfo) {
        onTargetChanged(true)
    }

    func dropExited(info: DropInfo) {
        onTargetChanged(false)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: validateDrop(info: info) ? .move : .forbidden)
    }

    func performDrop(info: DropInfo) -> Bool {
        let providers = info.itemProviders(for: [.plainText, .text])
        let ok = onPerform(providers)
        onTargetChanged(false)
        return ok
    }
}

private struct OptionalNoteDragModifier<Preview: View>: ViewModifier {
    let isEnabled: Bool
    let noteID: UUID
    let onDragStarted: () -> Void
    let preview: () -> Preview

    @ViewBuilder
    func body(content: Content) -> some View {
        if isEnabled {
            content.onDrag {
                onDragStarted()
                return NSItemProvider(object: noteID.uuidString as NSString)
            } preview: {
                preview()
            }
        } else {
            content
        }
    }
}

// MARK: - 条件付き標準 .searchable 修飾子

private struct OptionalSearchableModifier: ViewModifier {
    let isEnabled: Bool
    @Binding var text: String
    let prompt: String

    @ViewBuilder
    func body(content: Content) -> some View {
        if isEnabled {
            content.searchable(text: $text, placement: .toolbar, prompt: prompt)
        } else {
            content
        }
    }
}

// MARK: - 保存されない一時ホワイトボード（完全メモリ上）

final class WhiteboardController: ObservableObject {
    @Published var canUndo = false
    @Published var canRedo = false
    @Published var hasContent = false
    @Published var drawingRevision: Int = 0
    var drawing = PKDrawing()
    weak var canvasView: PKCanvasView?

    private var undoStack: [PKDrawing] = []
    private var redoStack: [PKDrawing] = []
    private var isApplyingProgrammatic = false
    private let maxHistory = 60

    func recordChange(_ newDrawing: PKDrawing) {
        guard !isApplyingProgrammatic else { return }
        if newDrawing.strokes.count == drawing.strokes.count &&
            newDrawing.dataRepresentation() == drawing.dataRepresentation() {
            return
        }
        undoStack.append(PKDrawing(strokes: drawing.strokes))
        if undoStack.count > maxHistory {
            undoStack.removeFirst(undoStack.count - maxHistory)
        }
        redoStack.removeAll()
        drawing = PKDrawing(strokes: newDrawing.strokes)
        updateUndoState()
    }

    func updateUndoState() {
        let nu = !undoStack.isEmpty
        let nr = !redoStack.isEmpty
        let hc = !(canvasView?.drawing.strokes.isEmpty ?? true) || !drawing.strokes.isEmpty
        if canUndo != nu { canUndo = nu }
        if canRedo != nr { canRedo = nr }
        if hasContent != hc { hasContent = hc }
    }

    func undo() {
        guard let previous = undoStack.popLast() else { return }
        let current = canvasView?.drawing ?? drawing
        redoStack.append(PKDrawing(strokes: current.strokes))
        apply(previous)
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        let current = canvasView?.drawing ?? drawing
        undoStack.append(PKDrawing(strokes: current.strokes))
        apply(next)
    }

    func clear() {
        let current = canvasView?.drawing ?? drawing
        if !current.strokes.isEmpty {
            undoStack.append(PKDrawing(strokes: current.strokes))
            if undoStack.count > maxHistory {
                undoStack.removeFirst(undoStack.count - maxHistory)
            }
            redoStack.removeAll()
        }
        apply(PKDrawing())
    }

    private func apply(_ target: PKDrawing) {
        let copy = PKDrawing(strokes: target.strokes)
        isApplyingProgrammatic = true
        drawing = copy
        drawingRevision &+= 1
        if let canvas = canvasView {
            canvas.drawing = PKDrawing(strokes: copy.strokes)
            canvas.undoManager?.removeAllActions()
            canvas.setNeedsDisplay()
        }
        updateUndoState()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            self.isApplyingProgrammatic = false
        }
    }
}

private struct EphemeralWhiteboardView: View {
    @ObservedObject var controller: WhiteboardController
    let paperStyle: PaperStyle
    let allowFingerDrawing: Bool
    let isDark: Bool

    var body: some View {
        ZStack {
            WhiteboardPaperBackground(style: paperStyle, isDark: isDark)
                .ignoresSafeArea()

            WhiteboardPKCanvas(
                controller: controller,
                allowFingerDrawing: allowFingerDrawing,
                isDark: isDark
            )
            .ignoresSafeArea(edges: .bottom)
        }
    }
}

private struct WhiteboardPaperBackground: View {
    let style: PaperStyle
    let isDark: Bool

    var body: some View {
        Canvas { context, size in
            let bg = isDark ? Color(red: 0.085, green: 0.088, blue: 0.098) : Color(white: 0.995)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(bg))

            guard style != .plain else { return }
            let step: CGFloat = 28
            let lineColor = isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.075)
            let dotColor = isDark ? Color.white.opacity(0.16) : Color.black.opacity(0.16)

            if style == .grid {
                var path = Path()
                var x: CGFloat = 0
                while x <= size.width {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                    x += step
                }
                var y: CGFloat = 0
                while y <= size.height {
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                    y += step
                }
                context.stroke(path, with: .color(lineColor), lineWidth: 0.6)
            } else if style == .dots {
                var y: CGFloat = step / 2
                while y < size.height {
                    var x: CGFloat = step / 2
                    while x < size.width {
                        context.fill(
                            Path(ellipseIn: CGRect(x: x - 1.2, y: y - 1.2, width: 2.4, height: 2.4)),
                            with: .color(dotColor)
                        )
                        x += step
                    }
                    y += step
                }
            }
        }
    }
}

private struct WhiteboardPKCanvas: UIViewRepresentable {
    @ObservedObject var controller: WhiteboardController
    let allowFingerDrawing: Bool
    let isDark: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(controller: controller)
    }

    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.drawingPolicy = allowFingerDrawing ? .anyInput : .pencilOnly
        canvas.alwaysBounceVertical = false
        canvas.alwaysBounceHorizontal = false
        canvas.delegate = context.coordinator
        canvas.overrideUserInterfaceStyle = isDark ? .dark : .light
        canvas.drawing = controller.drawing
        controller.canvasView = canvas

        let picker = PKToolPicker()
        context.coordinator.toolPicker = picker
        picker.setVisible(true, forFirstResponder: canvas)
        picker.addObserver(canvas)
        DispatchQueue.main.async {
            canvas.becomeFirstResponder()
            controller.updateUndoState()
        }
        return canvas
    }

    func updateUIView(_ uiView: PKCanvasView, context: Context) {
        controller.canvasView = uiView
        if context.coordinator.lastSyncedRevision != controller.drawingRevision {
            context.coordinator.lastSyncedRevision = controller.drawingRevision
            uiView.drawing = PKDrawing(strokes: controller.drawing.strokes)
            uiView.undoManager?.removeAllActions()
            uiView.setNeedsDisplay()
        }
        let targetPolicy: PKCanvasViewDrawingPolicy = allowFingerDrawing ? .anyInput : .pencilOnly
        if uiView.drawingPolicy != targetPolicy {
            uiView.drawingPolicy = targetPolicy
        }
        let targetStyle: UIUserInterfaceStyle = isDark ? .dark : .light
        if uiView.overrideUserInterfaceStyle != targetStyle {
            uiView.overrideUserInterfaceStyle = targetStyle
        }
        if let picker = context.coordinator.toolPicker {
            picker.setVisible(true, forFirstResponder: uiView)
            if !uiView.isFirstResponder {
                DispatchQueue.main.async {
                    uiView.becomeFirstResponder()
                }
            }
        }
    }

    static func dismantleUIView(_ uiView: PKCanvasView, coordinator: Coordinator) {
        coordinator.toolPicker?.setVisible(false, forFirstResponder: uiView)
        coordinator.toolPicker?.removeObserver(uiView)
        uiView.resignFirstResponder()
    }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        let controller: WhiteboardController
        var toolPicker: PKToolPicker?
        var lastSyncedRevision: Int = 0

        init(controller: WhiteboardController) {
            self.controller = controller
            self.lastSyncedRevision = controller.drawingRevision
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            let latest = PKDrawing(strokes: canvasView.drawing.strokes)
            DispatchQueue.main.async {
                self.controller.recordChange(latest)
            }
        }
    }
}
