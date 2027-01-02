import Foundation
import SwiftUI
import UIKit
import PencilKit
import PDFKit

// MARK: - 共有ツールピッカー

final class CanvasToolPicker: ObservableObject {
    static let shared = CanvasToolPicker()

    let picker = PKToolPicker()
    @Published var isVisible: Bool = true
    private(set) var isSuspended: Bool = false

    private weak var activeCanvas: PKCanvasView?
    private(set) var isDarkInkMode: Bool = false

    private init() {}

    func updateColorUserInterfaceStyle(isDark: Bool) {
        isDarkInkMode = isDark
        let style: UIUserInterfaceStyle = isDark ? .dark : .light
        picker.colorUserInterfaceStyle = style
        if let canvas = activeCanvas {
            canvas.overrideUserInterfaceStyle = style
            canvas.tool = picker.selectedTool
        }
    }

    /// 現在の操作対象キャンバスを登録してツールピッカーを表示する
    func setActive(_ canvas: PKCanvasView) {
        guard activeCanvas !== canvas else { return }
        if let old = activeCanvas {
            picker.removeObserver(old)
            picker.setVisible(false, forFirstResponder: old)
        }
        activeCanvas = canvas
        let style: UIUserInterfaceStyle = isDarkInkMode ? .dark : .light
        picker.colorUserInterfaceStyle = style
        canvas.overrideUserInterfaceStyle = style
        picker.addObserver(canvas)
        canvas.tool = picker.selectedTool
        if isSuspended {
            picker.setVisible(false, forFirstResponder: canvas)
            if canvas.isFirstResponder {
                canvas.resignFirstResponder()
            }
            return
        }
        refresh()
    }

    func deactivate(_ canvas: PKCanvasView) {
        guard activeCanvas === canvas else { return }
        picker.removeObserver(canvas)
        picker.setVisible(false, forFirstResponder: canvas)
        if canvas.isFirstResponder {
            canvas.resignFirstResponder()
        }
        activeCanvas = nil
    }

    func yieldForWebInput() {
        guard let canvas = activeCanvas else { return }
        picker.setVisible(false, forFirstResponder: canvas)
        if canvas.isFirstResponder {
            canvas.resignFirstResponder()
        }
    }

    func setSuspended(_ suspended: Bool) {
        isSuspended = suspended
        guard let canvas = activeCanvas else { return }
        if suspended {
            picker.setVisible(false, forFirstResponder: canvas)
            if canvas.isFirstResponder {
                canvas.resignFirstResponder()
            }
        } else {
            refresh()
        }
    }

    func show() {
        if !isVisible {
            isVisible = true
        }
        refresh()
    }

    func toggleVisibility() {
        isVisible.toggle()
        refresh()
    }

    /// ウィンドウへのアタッチ後や状態変化後に setVisible + becomeFirstResponder をやり直す
    func refresh() {
        guard let canvas = activeCanvas else { return }
        guard !isSuspended, canvas.window != nil, canvas.isUserInteractionEnabled else {
            picker.setVisible(false, forFirstResponder: canvas)
            if canvas.isFirstResponder {
                canvas.resignFirstResponder()
            }
            return
        }
        picker.setVisible(isVisible, forFirstResponder: canvas)
        if isVisible {
            if !canvas.isFirstResponder {
                canvas.becomeFirstResponder()
            }
        } else if canvas.isFirstResponder {
            canvas.resignFirstResponder()
        }
    }
}

// MARK: - ツールバー操作用コントローラ

final class CanvasController {
    weak var canvasView: PKCanvasView?
    var onDrawingReplaced: ((PKDrawing) -> Void)?

    func undo() {
        guard let canvas = canvasView, let manager = canvas.undoManager, manager.canUndo else { return }
        manager.undo()
    }

    func redo() {
        guard let canvas = canvasView, let manager = canvas.undoManager, manager.canRedo else { return }
        manager.redo()
    }

    func applyDrawingPolicy(_ policy: PKCanvasViewDrawingPolicy) {
        guard let canvas = canvasView else { return }
        canvas.drawingPolicy = policy
        canvas.panGestureRecognizer.minimumNumberOfTouches = (policy == .anyInput) ? 2 : 1
    }

    func clear() {
        guard let canvas = canvasView else { return }
        let prev = canvas.drawing
        guard !prev.strokes.isEmpty else { return }
        Self.applyDrawingWithUndo(
            PKDrawing(),
            previousDrawing: prev,
            on: canvas,
            actionName: "全消去",
            onChange: onDrawingReplaced
        )
    }

    /// 貼付・変形・削除・全消去を undoManager 経由で反映し、↩ / ↪ で自在に行き来できるようにする
    static func applyDrawingWithUndo(
        _ newDrawing: PKDrawing,
        previousDrawing: PKDrawing,
        on canvas: PKCanvasView,
        actionName: String,
        onChange: ((PKDrawing) -> Void)?
    ) {
        canvas.drawing = newDrawing
        onChange?(newDrawing)
        guard let manager = canvas.undoManager else { return }
        manager.registerUndo(withTarget: canvas) { [weak canvas] _ in
            guard let canvas = canvas else { return }
            applyDrawingWithUndo(
                previousDrawing,
                previousDrawing: newDrawing,
                on: canvas,
                actionName: actionName,
                onChange: onChange
            )
        }
        manager.setActionName(actionName)
    }
}

// MARK: - PencilKit キャンバス本体

final class PencilCanvasView: PKCanvasView {
    var onWindowChange: (() -> Void)?

    override var canBecomeFirstResponder: Bool { true }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        onWindowChange?()
    }
}

// MARK: - 紙面の背景（方眼 / ドット / 無地）

enum PaperPattern {
    private static let baseSpacing: CGFloat = 24
    private static let gridLineColorLight = UIColor(red: 0.78, green: 0.85, blue: 0.92, alpha: 1)
    private static let dotColorLight = UIColor(red: 0.70, green: 0.77, blue: 0.86, alpha: 1)
    private static let paperDark = UIColor(red: 0.078, green: 0.082, blue: 0.090, alpha: 1)
    private static let gridLineColorDark = UIColor(red: 0.17, green: 0.21, blue: 0.27, alpha: 1)
    private static let dotColorDark = UIColor(red: 0.28, green: 0.34, blue: 0.43, alpha: 1)

    static func backgroundColor(for style: PaperStyle, isDark: Bool, zoomScale: CGFloat = 1.0) -> UIColor {
        let base: UIColor = isDark ? paperDark : .white
        switch style {
        case .plain:
            return base
        case .grid:
            return tiledPattern(dots: false, isDark: isDark, zoomScale: zoomScale)
        case .dots:
            return tiledPattern(dots: true, isDark: isDark, zoomScale: zoomScale)
        }
    }

    private static func tiledPattern(dots: Bool, isDark: Bool, zoomScale: CGFloat) -> UIColor {
        let scale = max(UIScreen.main.scale, 1.0)
        let s = max(0.4, min(zoomScale, 4.0))
        // タイルサイズを整数ピクセルにスナップして、縮小・拡大時のドットの滲みや大きさムラをなくす
        let tilePx = max(8.0, round(baseSpacing * s * scale))
        let spacing = tilePx / scale
        let tile = CGSize(width: spacing, height: spacing)
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: tile, format: format)
        let base: UIColor = isDark ? paperDark : .white
        let lineCol = isDark ? gridLineColorDark : gridLineColorLight
        let dotCol = isDark ? dotColorDark : dotColorLight
        let image = renderer.image { rendererContext in
            let cg = rendererContext.cgContext
            base.setFill()
            cg.fill(CGRect(origin: .zero, size: tile))
            if dots {
                // 拡大しても水玉みたいに太りすぎないよう半径の上限を抑え、中央もピクセル揃えにする
                let targetR = max(0.8, min(1.05 * s, 1.75))
                let rPx = max(1.5, round(targetR * scale * 2.0) / 2.0)
                let r = rPx / scale
                let center = floor(tilePx / 2.0) / scale
                dotCol.setFill()
                cg.fillEllipse(in: CGRect(x: center - r, y: center - r, width: r * 2, height: r * 2))
            } else {
                let lwPx = max(1.0, round(0.65 * min(s, 1.6) * scale))
                let lw = lwPx / scale
                let offset = 0.5 / scale
                cg.setStrokeColor(lineCol.cgColor)
                cg.setLineWidth(lw)
                cg.move(to: CGPoint(x: offset, y: 0))
                cg.addLine(to: CGPoint(x: offset, y: spacing))
                cg.move(to: CGPoint(x: 0, y: offset))
                cg.addLine(to: CGPoint(x: spacing, y: offset))
                cg.strokePath()
            }
        }
        return UIColor(patternImage: image)
    }
}

// MARK: - 計算ノート用ホストビュー（PKCanvasView 自身がスクロール & 拡大縮小して常にクッキリ描画）

final class NoteCanvasHostView: UIView {
    let canvasView = PencilCanvasView(frame: .zero)
    let underlayView = UIView()
    let pdfContainerView = UIView()
    let screenshotView = UIImageView()
    private let deskOverlayView = UIView()
    private let deskMaskLayer = CAShapeLayer()
    private let paperBorderLayer = CAShapeLayer()
    private let pdfGapOverlayView = UIView()
    private let pdfGapMaskLayer = CAShapeLayer()
    private let pdfGapBorderLayer = CAShapeLayer()
    var isApplyingPDFInkGuard = false
    private var lastPDFStrokeCount: Int = 0

    var fixedPaperSize: CGSize? = nil {
        didSet {
            if oldValue != fixedPaperSize {
                hasInitializedFixedZoom = false
                applyTheme()
                applyContentSizeAndUnderlay(forcePattern: true)
            }
        }
    }
    var preferredTopInset: CGFloat = 0 {
        didSet {
            if abs(oldValue - preferredTopInset) > 0.5 && fixedPaperSize != nil {
                centerFixedPaper()
            }
        }
    }
    private var hasInitializedFixedZoom = false

    private var lastPatternScale: CGFloat = 1.0
    private var lastBaseWidth: CGFloat = 0
    private var lastBaseHeight: CGFloat = 0

    let transformOverlay = StrokeTransformOverlayView(frame: .zero)
    var isTransformMode: Bool = false {
        didSet {
            if oldValue != isTransformMode {
                if !isTransformMode {
                    transformOverlay.commitIfNeeded()
                }
                transformOverlay.isHidden = !isTransformMode
                transformOverlay.isUserInteractionEnabled = isTransformMode
                canvasView.isUserInteractionEnabled = !isTransformMode
                if isTransformMode {
                    bringSubviewToFront(transformOverlay)
                    transformOverlay.resetToIdle()
                } else {
                    CanvasToolPicker.shared.refresh()
                }
            }
        }
    }

    // PDF レイアウト・レンダリングキャッシュ
    private var pdfPageViews: [Int: UIImageView] = [:]
    private var pdfPageScales: [Int: CGFloat] = [:]
    private var pdfPageRects: [(index: Int, baseRect: CGRect)] = []
    private var pdfTotalBaseHeight: CGFloat = 0
    private var lastPDFDocID: ObjectIdentifier?
    private var lastPDFMode: PDFDisplayMode = .continuous
    private var lastPDFCurrentPage: Int = -1
    private var lastPDFLayoutWidth: CGFloat = 0
    private var lastViewportWidth: CGFloat = 0
    private var lastFitZoom: CGFloat = 1.0
    var pdfCanonicalWidth: CGFloat? = nil
    var onCanonicalWidthEstablished: ((CGFloat) -> Void)?

    var pdfDocument: PDFDocument? {
        didSet {
            let newID = pdfDocument.map(ObjectIdentifier.init)
            if newID != lastPDFDocID {
                clearPDFViews()
                lastPDFDocID = newID
                lastPDFLayoutWidth = 0
                lastViewportWidth = 0
                applyContentSizeAndUnderlay(forcePattern: false)
            }
        }
    }

    var pdfDisplayMode: PDFDisplayMode = .continuous {
        didSet {
            if oldValue != pdfDisplayMode {
                clearPDFViews()
                lastPDFMode = pdfDisplayMode
                lastPDFLayoutWidth = 0
                applyContentSizeAndUnderlay(forcePattern: false)
            }
        }
    }

    var pdfCurrentPage: Int = 0 {
        didSet {
            if oldValue != pdfCurrentPage {
                if pdfDisplayMode == .paged {
                    clearPDFViews()
                    lastPDFLayoutWidth = 0
                }
                lastPDFCurrentPage = pdfCurrentPage
                applyContentSizeAndUnderlay(forcePattern: false)
            }
        }
    }

    var canvasHeight: CGFloat = NoteItem.defaultCanvasHeight {
        didSet {
            if oldValue != canvasHeight {
                applyContentSizeAndUnderlay(forcePattern: false)
            }
        }
    }

    var paperStyle: PaperStyle = .grid {
        didSet {
            if oldValue != paperStyle {
                updatePattern(force: true)
            }
        }
    }

    var isDarkPaper: Bool = false {
        didSet {
            if oldValue != isDarkPaper {
                applyTheme()
            }
        }
    }

    var screenshot: UIImage? {
        didSet {
            screenshotView.image = screenshot
            screenshotView.isHidden = (screenshot == nil)
            syncUnderlayLayout(forcePattern: false)
            if screenshot != nil {
                canvasView.setContentOffset(.zero, animated: true)
            }
        }
    }

    private func clearPDFViews() {
        for v in pdfPageViews.values {
            v.removeFromSuperview()
        }
        pdfPageViews.removeAll()
        pdfPageScales.removeAll()
        pdfPageRects.removeAll()
        pdfTotalBaseHeight = 0
    }

    private func applyTheme() {
        let style: UIUserInterfaceStyle = isDarkPaper ? .dark : .light
        overrideUserInterfaceStyle = style
        canvasView.overrideUserInterfaceStyle = style
        let deskColor: UIColor = isDarkPaper
            ? UIColor(white: 0.08, alpha: 1)
            : UIColor(white: 0.90, alpha: 1)
        let paperBase: UIColor = isDarkPaper
            ? UIColor(red: 0.078, green: 0.082, blue: 0.090, alpha: 1)
            : .white
        backgroundColor = (fixedPaperSize != nil) ? deskColor : paperBase
        deskOverlayView.isHidden = (fixedPaperSize == nil)
        deskMaskLayer.fillColor = deskColor.cgColor
        paperBorderLayer.strokeColor = (isDarkPaper ? UIColor.white.withAlphaComponent(0.18) : UIColor.black.withAlphaComponent(0.14)).cgColor
        pdfGapMaskLayer.fillColor = paperBase.cgColor
        pdfGapBorderLayer.strokeColor = (isDarkPaper ? UIColor(white: 0.28, alpha: 1) : UIColor(white: 0.84, alpha: 1)).cgColor
        canvasView.backgroundColor = .clear
        updatePattern(force: true)
        if fixedPaperSize != nil {
            underlayView.layer.cornerRadius = 4
            underlayView.layer.masksToBounds = true
            underlayView.layer.shadowColor = UIColor.black.cgColor
            underlayView.layer.shadowOpacity = isDarkPaper ? 0.35 : 0.14
            underlayView.layer.shadowRadius = 10
            underlayView.layer.shadowOffset = CGSize(width: 0, height: 3)
        } else {
            underlayView.layer.cornerRadius = 0
            underlayView.layer.masksToBounds = false
            underlayView.layer.shadowOpacity = 0
        }
        screenshotView.layer.borderColor = (isDarkPaper ? UIColor(white: 0.28, alpha: 1) : UIColor(white: 0.82, alpha: 1)).cgColor
        let pageBorder = (isDarkPaper ? UIColor(white: 0.28, alpha: 1) : UIColor(white: 0.84, alpha: 1)).cgColor
        for iv in pdfPageViews.values {
            iv.layer.borderColor = pageBorder
        }
    }

    private func updatePattern(force: Bool) {
        let z = max(canvasView.minimumZoomScale, min(canvasView.zoomScale, canvasView.maximumZoomScale))
        if !force && abs(z - lastPatternScale) < 0.02 { return }
        lastPatternScale = z
        underlayView.backgroundColor = PaperPattern.backgroundColor(for: paperStyle, isDark: isDarkPaper, zoomScale: z)
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true

        canvasView.isOpaque = false
        canvasView.backgroundColor = .clear
        canvasView.isScrollEnabled = true
        canvasView.alwaysBounceVertical = true
        canvasView.showsVerticalScrollIndicator = true
        canvasView.showsHorizontalScrollIndicator = true
        canvasView.minimumZoomScale = 1.0
        canvasView.maximumZoomScale = 4.0
        canvasView.bouncesZoom = true
        canvasView.contentInsetAdjustmentBehavior = .never
        canvasView.contentInset = .zero
        addSubview(canvasView)

        underlayView.isUserInteractionEnabled = false
        canvasView.insertSubview(underlayView, at: 0)

        pdfContainerView.isUserInteractionEnabled = false
        pdfContainerView.backgroundColor = .clear
        underlayView.addSubview(pdfContainerView)

        screenshotView.contentMode = .scaleAspectFit
        screenshotView.isUserInteractionEnabled = false
        screenshotView.layer.borderWidth = 1
        screenshotView.isHidden = true
        underlayView.addSubview(screenshotView)

        deskOverlayView.isUserInteractionEnabled = false
        deskOverlayView.backgroundColor = .clear
        deskOverlayView.isHidden = true
        deskMaskLayer.fillRule = .evenOdd
        deskOverlayView.layer.addSublayer(deskMaskLayer)
        paperBorderLayer.fillColor = UIColor.clear.cgColor
        paperBorderLayer.lineWidth = 0.75
        deskOverlayView.layer.addSublayer(paperBorderLayer)
        addSubview(deskOverlayView)

        pdfGapOverlayView.isUserInteractionEnabled = false
        pdfGapOverlayView.backgroundColor = .clear
        pdfGapOverlayView.isHidden = true
        pdfGapMaskLayer.fillRule = .evenOdd
        pdfGapOverlayView.layer.addSublayer(pdfGapMaskLayer)
        pdfGapBorderLayer.fillColor = UIColor.clear.cgColor
        pdfGapBorderLayer.lineWidth = 1
        pdfGapOverlayView.layer.addSublayer(pdfGapBorderLayer)
        addSubview(pdfGapOverlayView)

        transformOverlay.isHidden = true
        transformOverlay.isUserInteractionEnabled = false
        transformOverlay.canvasView = canvasView
        addSubview(transformOverlay)

        applyTheme()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if canvasView.frame != bounds {
            canvasView.frame = bounds
        }
        if deskOverlayView.frame != bounds {
            deskOverlayView.frame = bounds
        }
        if pdfGapOverlayView.frame != bounds {
            pdfGapOverlayView.frame = bounds
        }
        if transformOverlay.frame != bounds {
            transformOverlay.frame = bounds
        }
        applyContentSizeAndUnderlay(forcePattern: false)
    }

    private func rebuildPDFPageRectsIfNeeded(baseWidth: CGFloat) {
        guard let doc = pdfDocument, doc.pageCount > 0, baseWidth > 20 else {
            if !pdfPageRects.isEmpty { clearPDFViews() }
            return
        }
        if abs(baseWidth - lastPDFLayoutWidth) < 0.5 && !pdfPageRects.isEmpty { return }
        lastPDFLayoutWidth = baseWidth
        pdfPageRects.removeAll()

        let hPad: CGFloat = 10
        let vPad: CGFloat = 10
        let gap: CGFloat = 14
        let availW = max(baseWidth - hPad * 2, 40)

        let indices: [Int]
        if pdfDisplayMode == .paged {
            let clamped = max(0, min(pdfCurrentPage, doc.pageCount - 1))
            indices = [clamped]
        } else {
            indices = Array(0..<doc.pageCount)
        }

        var y: CGFloat = vPad
        for idx in indices {
            guard let page = doc.page(at: idx) else { continue }
            let box = page.bounds(for: .cropBox)
            let rot = ((page.rotation % 360) + 360) % 360
            let pageW = (rot == 90 || rot == 270) ? box.height : box.width
            let pageH = (rot == 90 || rot == 270) ? box.width : box.height
            let safeW = max(pageW, 1)
            let safeH = max(pageH, 1)
            let drawH = availW * (safeH / safeW)
            let rect = CGRect(x: hPad, y: y, width: availW, height: drawH)
            pdfPageRects.append((index: idx, baseRect: rect))
            y += drawH + gap
        }
        pdfTotalBaseHeight = max(y - gap + vPad, 0)
    }

    private func effectiveBaseWidth() -> CGFloat {
        guard bounds.width > 20 else { return max(bounds.width, 1) }
        guard pdfDocument != nil else {
            // 通常ノートは縮小（0.4x）時にも PKCanvasView が右端で切れないよう横幅を十分に確保する
            let drawMaxX = canvasView.drawing.bounds.isNull ? 0 : canvasView.drawing.bounds.maxX
            let minPlainW = max(bounds.width, 1200)
            return max(minPlainW, drawMaxX + 160)
        }
        if let fixed = pdfCanonicalWidth, fixed > 100 {
            return fixed
        }
        if bounds.width > 100 {
            pdfCanonicalWidth = bounds.width
            let captured = bounds.width
            DispatchQueue.main.async { [weak self] in
                self?.onCanonicalWidthEstablished?(captured)
            }
            return captured
        }
        return bounds.width
    }

    private func applyContentSizeAndUnderlay(forcePattern: Bool) {
        guard bounds.width > 20 else { return }
        if let sheet = fixedPaperSize {
            let padX: CGFloat = 20
            let padTop: CGFloat = max(preferredTopInset, 0) + 16
            let padBottom: CGFloat = 24
            let availW = max(bounds.width - padX * 2, 80)
            let availH = max(bounds.height - padTop - padBottom, 80)
            let fitZoom = max(min(availW / sheet.width, availH / sheet.height), 0.15)
            let minZoom = fitZoom * 0.85
            let maxZoom = fitZoom * 5.0
            if abs(canvasView.minimumZoomScale - minZoom) > 0.002 {
                canvasView.minimumZoomScale = minZoom
            }
            if abs(canvasView.maximumZoomScale - maxZoom) > 0.01 {
                canvasView.maximumZoomScale = maxZoom
            }
            if !hasInitializedFixedZoom {
                hasInitializedFixedZoom = true
                canvasView.zoomScale = fitZoom
            }
            let z = max(canvasView.zoomScale, minZoom)
            let target = CGSize(width: sheet.width * z, height: sheet.height * z)
            if abs(canvasView.contentSize.width - target.width) > 0.5 || abs(canvasView.contentSize.height - target.height) > 0.5 {
                canvasView.contentSize = target
            }
            canvasView.alwaysBounceVertical = true
            canvasView.alwaysBounceHorizontal = true
            centerFixedPaper()
            syncUnderlayLayout(forcePattern: forcePattern)
            return
        }

        let baseWidth = effectiveBaseWidth()
        rebuildPDFPageRectsIfNeeded(baseWidth: baseWidth)

        let fitZoom = (pdfDocument != nil) ? max(bounds.width / max(baseWidth, 1), 0.25) : 1.0
        let minZoom = (pdfDocument != nil) ? max(fitZoom * 0.6, 0.25) : 0.4
        let maxZoom = max(fitZoom * 4.0, 4.0)
        if abs(canvasView.minimumZoomScale - minZoom) > 0.002 {
            canvasView.minimumZoomScale = minZoom
        }
        if abs(canvasView.maximumZoomScale - maxZoom) > 0.01 {
            canvasView.maximumZoomScale = maxZoom
        }

        // 分割線ドラッグ・端末回転時、PDF と手書きが一緒に縮尺するよう相対ズーム倍率を保つ
        if pdfDocument != nil && abs(bounds.width - lastViewportWidth) > 0.5 {
            let wasInitialized = lastViewportWidth > 20
            let prevRatio = wasInitialized ? max(canvasView.zoomScale / max(lastFitZoom, 0.2), 0.6) : 1.0
            let targetZoom = (abs(prevRatio - 1.0) <= 0.03) ? fitZoom : max(minZoom, min(maxZoom, fitZoom * prevRatio))
            lastViewportWidth = bounds.width
            lastFitZoom = fitZoom
            if abs(canvasView.zoomScale - targetZoom) > 0.002 {
                canvasView.zoomScale = targetZoom
            }
        } else if pdfDocument == nil {
            lastViewportWidth = bounds.width
            lastFitZoom = 1.0
        }

        let pdfMinHeight: CGFloat = (pdfDocument != nil) ? pdfTotalBaseHeight : 0
        let baseHeight = max(max(canvasHeight, pdfMinHeight), bounds.height / max(fitZoom, 0.25))
        let z = max(canvasView.zoomScale, 0.2)
        let targetW = max(baseWidth * z, bounds.width)
        let targetH = max(baseHeight * z, bounds.height)
        let widthChanged = abs(baseWidth - lastBaseWidth) > 0.5
        let heightChanged = abs(baseHeight - lastBaseHeight) > 0.5
        if widthChanged || heightChanged || canvasView.contentSize.width < bounds.width - 0.5 {
            lastBaseWidth = baseWidth
            lastBaseHeight = baseHeight
            let target = CGSize(width: targetW, height: targetH)
            if abs(canvasView.contentSize.width - target.width) > 0.5 || abs(canvasView.contentSize.height - target.height) > 0.5 {
                canvasView.contentSize = target
            }
        }
        syncUnderlayLayout(forcePattern: forcePattern)
    }

    func centerFixedPaper() {
        guard let sheet = fixedPaperSize, bounds.width > 20 else { return }
        let z = max(canvasView.zoomScale, 0.15)
        let contentW = sheet.width * z
        let contentH = sheet.height * z
        let topBar = max(preferredTopInset, 0)
        let padX: CGFloat = 16
        let padBottom: CGFloat = 16
        let availH = max(bounds.height - topBar - padBottom, 60)

        let insetH = max((bounds.width - contentW) / 2, padX)
        let insetTop = topBar + max((availH - contentH) / 2, 14)
        let insetBottom = max((availH - contentH) / 2, 14) + padBottom
        let targetInset = UIEdgeInsets(top: insetTop, left: insetH, bottom: insetBottom, right: insetH)
        if abs(canvasView.contentInset.top - targetInset.top) > 0.5 ||
            abs(canvasView.contentInset.left - targetInset.left) > 0.5 ||
            abs(canvasView.contentInset.bottom - targetInset.bottom) > 0.5 {
            canvasView.contentInset = targetInset
        }
        updateDeskOverlay()
    }

    func updateDeskOverlay() {
        guard let sheet = fixedPaperSize, bounds.width > 20 else {
            deskOverlayView.isHidden = true
            return
        }
        deskOverlayView.isHidden = false
        let z = max(canvasView.zoomScale, 0.15)
        let paperFrameInCanvas = CGRect(x: 0, y: 0, width: sheet.width * z, height: sheet.height * z)
        if underlayView.frame != paperFrameInCanvas {
            underlayView.frame = paperFrameInCanvas
        }
        let paperInHost = canvasView.convert(paperFrameInCanvas, to: self)

        let outerPath = UIBezierPath(rect: bounds)
        let holePath = UIBezierPath(roundedRect: paperInHost, cornerRadius: 4)
        outerPath.append(holePath)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        deskMaskLayer.frame = bounds
        deskMaskLayer.path = outerPath.cgPath
        paperBorderLayer.frame = bounds
        paperBorderLayer.path = holePath.cgPath
        CATransaction.commit()
        bringSubviewToFront(deskOverlayView)
        bringSubviewToFront(transformOverlay)
    }

    func updatePDFGapOverlay() {
        guard fixedPaperSize == nil, pdfDocument != nil, !pdfPageRects.isEmpty, bounds.width > 20 else {
            pdfGapOverlayView.isHidden = true
            return
        }
        pdfGapOverlayView.isHidden = false
        if pdfGapOverlayView.frame != bounds {
            pdfGapOverlayView.frame = bounds
        }
        let z = max(canvasView.zoomScale, 0.15)
        let outerPath = UIBezierPath(rect: bounds)
        let borderPath = UIBezierPath()
        for entry in pdfPageRects {
            let scaled = CGRect(
                x: entry.baseRect.minX * z,
                y: entry.baseRect.minY * z,
                width: entry.baseRect.width * z,
                height: entry.baseRect.height * z
            )
            let inHost = canvasView.convert(scaled, to: self)
            if inHost.maxY < -20 || inHost.minY > bounds.height + 20 { continue }
            let rectPath = UIBezierPath(rect: inHost)
            outerPath.append(rectPath)
            borderPath.append(rectPath)
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        pdfGapMaskLayer.frame = bounds
        pdfGapMaskLayer.path = outerPath.cgPath
        pdfGapBorderLayer.frame = bounds
        pdfGapBorderLayer.path = borderPath.cgPath
        CATransaction.commit()
        bringSubviewToFront(pdfGapOverlayView)
        bringSubviewToFront(transformOverlay)
    }

    func resetPDFStrokeGuard() {
        lastPDFStrokeCount = canvasView.drawing.strokes.count
    }

    /// PDF の余白・ページ境界ギャップから開始された新規ストロークを除外する
    /// 戻り値: true の場合は canvasView.drawing を差し替え済み
    @discardableResult
    func enforcePDFPageBoundsOnNewStrokes() -> Bool {
        guard pdfDocument != nil, !pdfPageRects.isEmpty else {
            lastPDFStrokeCount = canvasView.drawing.strokes.count
            return false
        }
        let strokes = canvasView.drawing.strokes
        let currentCount = strokes.count
        guard currentCount > lastPDFStrokeCount else {
            lastPDFStrokeCount = currentCount
            return false
        }

        let grace: CGFloat = 2.0
        let allowedRects = pdfPageRects.map { $0.baseRect.insetBy(dx: -grace, dy: -grace) }
        var kept = Array(strokes.prefix(lastPDFStrokeCount))
        var droppedAny = false

        for stroke in strokes.suffix(from: lastPDFStrokeCount) {
            let startsInsidePage: Bool
            if stroke.path.count > 0 {
                let firstLoc = stroke.path[0].location
                startsInsidePage = allowedRects.contains(where: { $0.contains(firstLoc) })
            } else {
                let b = stroke.renderBounds
                startsInsidePage = allowedRects.contains(where: { $0.intersects(b) })
            }
            if startsInsidePage {
                kept.append(stroke)
            } else {
                droppedAny = true
            }
        }

        if droppedAny {
            isApplyingPDFInkGuard = true
            let filtered = PKDrawing(strokes: kept)
            canvasView.drawing = filtered
            lastPDFStrokeCount = filtered.strokes.count
            DispatchQueue.main.async { [weak self] in
                self?.isApplyingPDFInkGuard = false
            }
            return true
        }
        lastPDFStrokeCount = currentCount
        return false
    }

    func ensureContentCoversViewportAfterZoom(forcePattern: Bool) {
        if fixedPaperSize != nil {
            centerFixedPaper()
            syncUnderlayLayout(forcePattern: forcePattern)
            return
        }
        let z = max(canvasView.zoomScale, 0.2)
        let baseWidth = effectiveBaseWidth()
        let pdfMinHeight: CGFloat = (pdfDocument != nil) ? pdfTotalBaseHeight : 0
        let fitZoom = (pdfDocument != nil) ? max(bounds.width / max(baseWidth, 1), 0.25) : 1.0
        let baseHeight = max(max(canvasHeight, pdfMinHeight), bounds.height / max(fitZoom, 0.25))
        let targetW = max(baseWidth * z, bounds.width)
        let targetH = max(baseHeight * z, bounds.height)
        if abs(canvasView.contentSize.width - targetW) > 0.5 || abs(canvasView.contentSize.height - targetH) > 0.5 {
            canvasView.contentSize = CGSize(width: targetW, height: targetH)
        }
        syncUnderlayLayout(forcePattern: forcePattern)
    }

    func syncUnderlayLayout(forcePattern: Bool) {
        if let sheet = fixedPaperSize {
            let z = max(canvasView.zoomScale, 0.15)
            let frame = CGRect(x: 0, y: 0, width: sheet.width * z, height: sheet.height * z)
            if underlayView.frame != frame {
                underlayView.frame = frame
            }
            if pdfContainerView.frame != underlayView.bounds {
                pdfContainerView.frame = underlayView.bounds
            }
            canvasView.sendSubviewToBack(underlayView)
            updatePattern(force: forcePattern)
            updateDeskOverlay()
            return
        }
        let z = max(canvasView.zoomScale, 0.2)
        let baseWidth = effectiveBaseWidth()
        rebuildPDFPageRectsIfNeeded(baseWidth: baseWidth)
        let fitZoom = (pdfDocument != nil) ? max(bounds.width / max(baseWidth, 1), 0.25) : 1.0
        let pdfMinHeight: CGFloat = (pdfDocument != nil) ? pdfTotalBaseHeight : 0
        let baseHeight = max(max(canvasHeight, pdfMinHeight), bounds.height / max(fitZoom, 0.25))
        let w = max(canvasView.contentSize.width, max(baseWidth * z, bounds.width))
        let h = max(canvasView.contentSize.height, max(baseHeight * z, bounds.height))
        let frame = CGRect(x: 0, y: 0, width: w, height: h)
        if underlayView.frame != frame {
            underlayView.frame = frame
        }
        if pdfContainerView.frame != underlayView.bounds {
            pdfContainerView.frame = underlayView.bounds
        }
        canvasView.sendSubviewToBack(underlayView)
        updatePattern(force: forcePattern)
        layoutPDFPages(zoomScale: z, forceRender: forcePattern)
        updatePDFGapOverlay()
        let screenshotBaseW = (pdfDocument != nil) ? baseWidth : max(bounds.width, 1)
        layoutScreenshot(baseWidth: screenshotBaseW, zoomScale: z)
    }

    private func layoutPDFPages(zoomScale: CGFloat, forceRender: Bool) {
        guard let doc = pdfDocument, !pdfPageRects.isEmpty else {
            if !pdfPageViews.isEmpty { clearPDFViews() }
            return
        }
        let visibleTop = canvasView.contentOffset.y - bounds.height * 0.8
        let visibleBottom = canvasView.contentOffset.y + bounds.height * 1.8
        let targetScale = min(UIScreen.main.scale * min(zoomScale, 2.5), 4.0)
        let borderColor = (isDarkPaper ? UIColor(white: 0.28, alpha: 1) : UIColor(white: 0.84, alpha: 1)).cgColor

        var activeIndices = Set<Int>()
        for entry in pdfPageRects {
            let scaled = CGRect(
                x: entry.baseRect.minX * zoomScale,
                y: entry.baseRect.minY * zoomScale,
                width: entry.baseRect.width * zoomScale,
                height: entry.baseRect.height * zoomScale
            )
            let isNear = (scaled.maxY >= visibleTop && scaled.minY <= visibleBottom)
            if !isNear { continue }
            activeIndices.insert(entry.index)

            let iv: UIImageView
            if let existing = pdfPageViews[entry.index] {
                iv = existing
            } else {
                let created = UIImageView()
                created.backgroundColor = .white
                created.contentMode = .scaleToFill
                created.layer.borderWidth = 1
                created.layer.borderColor = borderColor
                created.isUserInteractionEnabled = false
                pdfContainerView.addSubview(created)
                pdfPageViews[entry.index] = created
                iv = created
            }
            if iv.frame != scaled {
                iv.frame = scaled
            }

            let prevScale = pdfPageScales[entry.index] ?? 0
            let needsRender = iv.image == nil || forceRender || abs(targetScale - prevScale) >= 0.4
            if needsRender, let page = doc.page(at: entry.index) {
                let aspect = entry.baseRect.height / max(entry.baseRect.width, 1)
                let rawW = entry.baseRect.width * targetScale
                let rawH = entry.baseRect.height * targetScale
                let maxDim: CGFloat = 2400
                let cappedW = max(min(rawW, maxDim), 100)
                let cappedH = (rawW > maxDim) ? (cappedW * aspect) : max(min(rawH, maxDim), 100)
                iv.image = page.thumbnail(of: CGSize(width: cappedW, height: cappedH), for: .cropBox)
                pdfPageScales[entry.index] = targetScale
            }
        }

        // 遠く離れたページはメモリ節約のため解放（連続スクロールで大量ページでも軽い）
        if pdfDisplayMode == .continuous {
            for (idx, iv) in pdfPageViews where !activeIndices.contains(idx) {
                iv.removeFromSuperview()
                pdfPageViews[idx] = nil
                pdfPageScales[idx] = nil
            }
        }
    }

    private func layoutScreenshot(baseWidth: CGFloat, zoomScale: CGFloat) {
        guard let image = screenshot, image.size.width > 0, image.size.height > 0 else {
            screenshotView.frame = .zero
            return
        }
        let padding: CGFloat = 16
        let availableWidth = max(baseWidth - padding * 2, 40)
        let scale = min(1, availableWidth / image.size.width)
        let width = image.size.width * scale
        let height = image.size.height * scale
        screenshotView.frame = CGRect(
            x: (baseWidth - width) / 2 * zoomScale,
            y: padding * zoomScale,
            width: width * zoomScale,
            height: height * zoomScale
        )
    }
}

// MARK: - ノート間ベクター手書きクリップボード

final class StrokeClipboard {
    static let shared = StrokeClipboard()
    private(set) var strokes: [PKStroke] = []
    private(set) var sourceBounds: CGRect = .zero

    var hasContent: Bool { !strokes.isEmpty }

    func copy(strokes: [PKStroke], bounds: CGRect) {
        guard !strokes.isEmpty, !bounds.isNull, !bounds.isEmpty else { return }
        self.strokes = strokes
        self.sourceBounds = bounds
    }

    static func copyAll(from drawing: PKDrawing) -> Int {
        let strokes = drawing.strokes
        let bounds = drawing.bounds
        guard !strokes.isEmpty, !bounds.isNull, !bounds.isEmpty else { return 0 }
        shared.copy(strokes: strokes, bounds: bounds)
        return strokes.count
    }

    /// モノクロ（無彩色）の白⇄黒のみを反転し、青・赤・緑などのカラー線はそのまま残す
    static func flipMonochromeStrokes(_ strokes: [PKStroke], onlyWhiteToBlack: Bool = false) -> [PKStroke] {
        return strokes.map { stroke in
            let col = stroke.ink.color
            var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            if col.getHue(&h, saturation: &s, brightness: &b, alpha: &a) {
                if s < 0.16 && b > 0.80 {
                    var copy = stroke
                    copy.ink = PKInk(stroke.ink.inkType, color: UIColor(white: 0.05, alpha: a))
                    return copy
                } else if !onlyWhiteToBlack && s < 0.16 && b < 0.22 {
                    var copy = stroke
                    copy.ink = PKInk(stroke.ink.inkType, color: UIColor(white: 0.96, alpha: a))
                    return copy
                }
            } else {
                var w: CGFloat = 0, wa: CGFloat = 0
                if col.getWhite(&w, alpha: &wa) {
                    if w > 0.80 {
                        var copy = stroke
                        copy.ink = PKInk(stroke.ink.inkType, color: UIColor(white: 0.05, alpha: wa))
                        return copy
                    } else if !onlyWhiteToBlack && w < 0.22 {
                        var copy = stroke
                        copy.ink = PKInk(stroke.ink.inkType, color: UIColor(white: 0.96, alpha: wa))
                        return copy
                    }
                }
            }
            return stroke
        }
    }
}

// MARK: - 投げ縄リサイズ・移動・範囲指定貼付オーバーレイ（120Hz GPU プレビュー、確定時に1回だけ PKStroke 変換）

final class StrokeTransformOverlayView: UIView {
    enum Phase {
        case idle
        case marquee(start: CGPoint, current: CGPoint)
        case selected
    }

    enum DragHandle {
        case none
        case move
        case topLeft
        case topRight
        case bottomLeft
        case bottomRight
    }

    weak var canvasView: PKCanvasView?
    var onCommitDrawing: ((PKDrawing) -> Void)?
    var onExitRequest: (() -> Void)?
    var onClipboardUpdated: (() -> Void)?
    /// クリップボードからの貼付が確定したときに呼ばれる（範囲選択の移動・拡大縮小の確定では呼ばれない）。
    var onPasteCommitted: (() -> Void)?
    /// 貼付プレビューが取消・削除されたときに呼ばれる（保留中の完了待ちなどを破棄する）。
    var onPasteAborted: (() -> Void)?

    private var phase: Phase = .idle
    private var isPlacingPaste: Bool = false
    /// 現在の選択がクリップボードからの貼付配置かどうか（確定時に onPasteCommitted を呼ぶ判定用）。
    private var didPasteFromClipboard: Bool = false
    private var activeHandle: DragHandle = .none
    private var dragStartPoint: CGPoint = .zero
    private var dragStartRect: CGRect = .zero
    private var isPinching: Bool = false
    private var pinchStartRect: CGRect = .zero
    private var pinchStartMidBase: CGPoint = .zero
    /// ピンチ中に実際に拡大縮小が起きたか（2本指の平行移動だけならスクロール側に任せる）。
    private var pinchDidScale: Bool = false
    /// 範囲選択モード中の2本指スクロール用。
    private var twoFingerPan: UIPanGestureRecognizer!
    private var panGesture: UIPanGestureRecognizer!
    private var pinchGesture: UIPinchGestureRecognizer!
    private var twoFingerLastPoint: CGPoint = .zero

    private var originalDrawing: PKDrawing?
    private var unselectedStrokes: [PKStroke] = []
    private var selectedStrokes: [PKStroke] = []
    private var originalBounds: CGRect = .zero
    private var currentBaseRect: CGRect = .zero
    private let previewPad: CGFloat = 10

    private let previewImageView = UIImageView()
    private let marqueeLayer = CAShapeLayer()
    private let selectionBorderLayer = CAShapeLayer()
    private let handleViews: [UIView] = (0..<4).map { _ in UIView() }
    private let hintPill = UIView()
    private let hintLabel = UILabel()
    private let selectAllButton = UIButton(type: .system)
    private let pasteButton = UIButton(type: .system)
    private let exitButton = UIButton(type: .system)
    private let actionBar = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        clipsToBounds = true

        previewImageView.contentMode = .scaleToFill
        previewImageView.isUserInteractionEnabled = false
        previewImageView.isHidden = true
        addSubview(previewImageView)

        marqueeLayer.fillColor = UIColor.systemBlue.withAlphaComponent(0.10).cgColor
        marqueeLayer.strokeColor = UIColor.systemBlue.cgColor
        marqueeLayer.lineWidth = 1.8
        marqueeLayer.lineDashPattern = [6, 4]
        marqueeLayer.isHidden = true
        layer.addSublayer(marqueeLayer)

        selectionBorderLayer.fillColor = UIColor.systemBlue.withAlphaComponent(0.05).cgColor
        selectionBorderLayer.strokeColor = UIColor.systemBlue.cgColor
        selectionBorderLayer.lineWidth = 2.0
        selectionBorderLayer.lineDashPattern = [7, 4]
        selectionBorderLayer.isHidden = true
        layer.addSublayer(selectionBorderLayer)

        for hv in handleViews {
            hv.frame = CGRect(x: 0, y: 0, width: 22, height: 22)
            hv.backgroundColor = .white
            hv.layer.cornerRadius = 11
            hv.layer.borderColor = UIColor.systemBlue.cgColor
            hv.layer.borderWidth = 2.5
            hv.layer.shadowColor = UIColor.black.cgColor
            hv.layer.shadowOpacity = 0.22
            hv.layer.shadowRadius = 3
            hv.layer.shadowOffset = CGSize(width: 0, height: 1)
            hv.isUserInteractionEnabled = false
            hv.isHidden = true
            addSubview(hv)
        }

        setupHintPill()
        setupActionBar()

        panGesture = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        panGesture.maximumNumberOfTouches = 1
        panGesture.delegate = self
        addGestureRecognizer(panGesture)

        pinchGesture = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        pinchGesture.delegate = self
        addGestureRecognizer(pinchGesture)

        // 範囲選択モード中のスクロールは2本指ドラッグで行う（1本指は囲み・移動用）。
        // キャンバス自体は変形モード中はタッチ無効のため、ここで contentOffset を直接動かす。
        twoFingerPan = UIPanGestureRecognizer(target: self, action: #selector(handleTwoFingerPan(_:)))
        twoFingerPan.minimumNumberOfTouches = 2
        twoFingerPan.maximumNumberOfTouches = 2
        twoFingerPan.delegate = self
        addGestureRecognizer(twoFingerPan)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupHintPill() {
        hintPill.backgroundColor = UIColor.secondarySystemBackground.withAlphaComponent(0.95)
        hintPill.layer.cornerRadius = 18
        hintPill.layer.borderColor = UIColor.separator.cgColor
        hintPill.layer.borderWidth = 0.5
        hintPill.layer.shadowColor = UIColor.black.cgColor
        hintPill.layer.shadowOpacity = 0.14
        hintPill.layer.shadowRadius = 6
        hintPill.layer.shadowOffset = CGSize(width: 0, height: 2)

        hintLabel.text = "囲んで選択・2本指でスクロール"
        hintLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        hintLabel.textColor = .label

        selectAllButton.setTitle("全選択", for: .normal)
        selectAllButton.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        selectAllButton.setTitleColor(.label, for: .normal)
        selectAllButton.backgroundColor = .tertiarySystemFill
        selectAllButton.layer.cornerRadius = 8
        selectAllButton.contentEdgeInsets = UIEdgeInsets(top: 5, left: 9, bottom: 5, right: 9)
        selectAllButton.addTarget(self, action: #selector(tapSelectAll), for: .touchUpInside)

        pasteButton.setTitle("貼付", for: .normal)
        pasteButton.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        pasteButton.setTitleColor(.white, for: .normal)
        pasteButton.backgroundColor = .systemGreen
        pasteButton.layer.cornerRadius = 8
        pasteButton.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        pasteButton.addTarget(self, action: #selector(tapPasteMode), for: .touchUpInside)
        pasteButton.isHidden = !StrokeClipboard.shared.hasContent

        exitButton.setTitle("完了", for: .normal)
        exitButton.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        exitButton.addTarget(self, action: #selector(tapExit), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [hintLabel, selectAllButton, pasteButton, exitButton])
        stack.axis = .horizontal
        stack.spacing = 8
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        hintPill.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: hintPill.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: hintPill.trailingAnchor, constant: -12),
            stack.topAnchor.constraint(equalTo: hintPill.topAnchor, constant: 6),
            stack.bottomAnchor.constraint(equalTo: hintPill.bottomAnchor, constant: -6)
        ])
        addSubview(hintPill)
    }

    /// iOS 26 純正の Liquid Glass カプセル（下のページ送り・…ボタンと同じ見た目）。
    /// 不透明 tint や自前の枠線・影を重ねず、紙の明暗に合わせてライト/ダークを切り替える。
    private func setupActionBar() {
        actionBar.backgroundColor = .clear
        actionBar.isHidden = true

        let items: [UIButton] = [
            makeMenuItem(title: "コピー", action: #selector(tapCopy)),
            makeMenuItem(title: "白⇄黒", action: #selector(tapFlipInk)),
            makeMenuItem(title: "−", action: #selector(tapShrink)),
            makeMenuItem(title: "＋", action: #selector(tapGrow)),
            makeMenuItem(title: "削除", textColor: .systemRed, action: #selector(tapDelete)),
            makeMenuItem(title: "取消", action: #selector(tapCancel)),
            makeMenuItem(title: "確定", textColor: .systemBlue, weight: .semibold, action: #selector(tapCommit))
        ]
        var arranged: [UIView] = []
        for (i, item) in items.enumerated() {
            if i > 0 { arranged.append(makeMenuDivider()) }
            arranged.append(item)
        }

        let stack = UIStackView(arrangedSubviews: arranged)
        stack.axis = .horizontal
        stack.spacing = 1
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false

        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            // 白ティントを厚く塗るとガラスの透過・縁ハイライト・影が潰れるため、
            // 標準 .regular を素のままカプセルに適用し、中身は contentView に配置する。
            let glass = UIGlassEffect(style: .regular)
            glass.isInteractive = true
            let effectView = UIVisualEffectView(effect: glass)
            effectView.cornerConfiguration = .capsule()
            effectView.translatesAutoresizingMaskIntoConstraints = false
            actionBar.addSubview(effectView)
            NSLayoutConstraint.activate([
                effectView.leadingAnchor.constraint(equalTo: actionBar.leadingAnchor),
                effectView.trailingAnchor.constraint(equalTo: actionBar.trailingAnchor),
                effectView.topAnchor.constraint(equalTo: actionBar.topAnchor),
                effectView.bottomAnchor.constraint(equalTo: actionBar.bottomAnchor)
            ])
            effectView.contentView.addSubview(stack)
            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: effectView.contentView.leadingAnchor, constant: 10),
                stack.trailingAnchor.constraint(equalTo: effectView.contentView.trailingAnchor, constant: -10),
                stack.topAnchor.constraint(equalTo: effectView.contentView.topAnchor, constant: 4),
                stack.bottomAnchor.constraint(equalTo: effectView.contentView.bottomAnchor, constant: -4)
            ])
            actionBar.layer.borderWidth = 0
            actionBar.layer.shadowOpacity = 0
        } else {
            attachFallbackGlassBar(stack: stack)
        }
        #else
        attachFallbackGlassBar(stack: stack)
        #endif
        addSubview(actionBar)
    }

    private func attachFallbackGlassBar(stack: UIStackView) {
        let blur = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))
        blur.layer.cornerRadius = 22
        blur.clipsToBounds = true
        blur.translatesAutoresizingMaskIntoConstraints = false
        actionBar.addSubview(blur)
        NSLayoutConstraint.activate([
            blur.leadingAnchor.constraint(equalTo: actionBar.leadingAnchor),
            blur.trailingAnchor.constraint(equalTo: actionBar.trailingAnchor),
            blur.topAnchor.constraint(equalTo: actionBar.topAnchor),
            blur.bottomAnchor.constraint(equalTo: actionBar.bottomAnchor)
        ])
        blur.contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: blur.contentView.leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: blur.contentView.trailingAnchor, constant: -10),
            stack.topAnchor.constraint(equalTo: blur.contentView.topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: blur.contentView.bottomAnchor, constant: -4)
        ])
        actionBar.layer.cornerRadius = 22
        actionBar.layer.shadowColor = UIColor.black.cgColor
        actionBar.layer.shadowOpacity = 0.14
        actionBar.layer.shadowRadius = 10
        actionBar.layer.shadowOffset = CGSize(width: 0, height: 3)
    }

    private func syncActionBarAppearance() {
        let isDark = (canvasView?.traitCollection.userInterfaceStyle == .dark)
        actionBar.overrideUserInterfaceStyle = isDark ? .dark : .light
    }

    /// ガラスカプセル内のテキストボタン（紙の明暗に合わせて自動配色）。
    private func makeMenuItem(
        title: String,
        textColor: UIColor = .label,
        weight: UIFont.Weight = .semibold,
        action: Selector
    ) -> UIButton {
        let btn = UIButton(type: .system)
        btn.setTitle(title, for: .normal)
        btn.setTitleColor(textColor, for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: weight)
        btn.backgroundColor = .clear
        btn.contentEdgeInsets = UIEdgeInsets(top: 7, left: 8, bottom: 7, right: 8)
        btn.addTarget(self, action: action, for: .touchUpInside)
        return btn
    }

    /// 項目の間の細い縦の区切り線。
    private func makeMenuDivider() -> UIView {
        let v = UIView()
        v.backgroundColor = UIColor.separator.withAlphaComponent(0.55)
        v.translatesAutoresizingMaskIntoConstraints = false
        v.widthAnchor.constraint(equalToConstant: 0.5).isActive = true
        v.heightAnchor.constraint(equalToConstant: 18).isActive = true
        return v
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let pillSize = hintPill.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        hintPill.frame = CGRect(
            x: max(8, (bounds.width - pillSize.width) / 2),
            y: 12,
            width: pillSize.width,
            height: max(pillSize.height, 36)
        )
        if case .selected = phase {
            updateSelectionVisuals()
        }
    }

    func resetToIdle(message: String? = nil) {
        phase = .idle
        isPlacingPaste = false
        didPasteFromClipboard = false
        activeHandle = .none
        isPinching = false
        originalDrawing = nil
        unselectedStrokes = []
        selectedStrokes = []
        previewImageView.image = nil
        previewImageView.isHidden = true
        marqueeLayer.isHidden = true
        selectionBorderLayer.isHidden = true
        for hv in handleViews { hv.isHidden = true }
        actionBar.isHidden = true
        hintPill.isHidden = false
        hintLabel.text = message ?? "囲んで選択・2本指でスクロール"
        updatePasteButtonUI()
        setNeedsLayout()
    }

    private func updatePasteButtonUI() {
        let hasCopy = StrokeClipboard.shared.hasContent
        pasteButton.isHidden = !hasCopy
        if isPlacingPaste {
            pasteButton.setTitle("指定中", for: .normal)
            pasteButton.backgroundColor = .systemOrange
            marqueeLayer.fillColor = UIColor.systemGreen.withAlphaComponent(0.12).cgColor
            marqueeLayer.strokeColor = UIColor.systemGreen.cgColor
        } else {
            pasteButton.setTitle("貼付", for: .normal)
            pasteButton.backgroundColor = .systemGreen
            marqueeLayer.fillColor = UIColor.systemBlue.withAlphaComponent(0.10).cgColor
            marqueeLayer.strokeColor = UIColor.systemBlue.cgColor
        }
    }

    func commitIfNeeded() {
        if case .selected = phase {
            commitSelection()
        } else {
            resetToIdle()
        }
    }

    func restoreOriginalIfNeeded() {
        if case .selected = phase, let orig = originalDrawing {
            canvasView?.drawing = orig
        }
        resetToIdle()
    }

    private func screenToBase(_ pt: CGPoint) -> CGPoint {
        guard let cv = canvasView else { return pt }
        let z = max(cv.zoomScale, 0.2)
        return CGPoint(
            x: (pt.x + cv.contentOffset.x) / z,
            y: (pt.y + cv.contentOffset.y) / z
        )
    }

    private func baseRectToScreen(_ r: CGRect) -> CGRect {
        guard let cv = canvasView else { return r }
        let z = max(cv.zoomScale, 0.2)
        return CGRect(
            x: r.minX * z - cv.contentOffset.x,
            y: r.minY * z - cv.contentOffset.y,
            width: r.width * z,
            height: r.height * z
        )
    }

    private func hitTestHandle(at pt: CGPoint) -> DragHandle {
        guard case .selected = phase else { return .none }
        let sr = baseRectToScreen(currentBaseRect)
        let corners: [(DragHandle, CGPoint)] = [
            (.topLeft, CGPoint(x: sr.minX, y: sr.minY)),
            (.topRight, CGPoint(x: sr.maxX, y: sr.minY)),
            (.bottomLeft, CGPoint(x: sr.minX, y: sr.maxY)),
            (.bottomRight, CGPoint(x: sr.maxX, y: sr.maxY))
        ]
        for (h, c) in corners {
            if hypot(pt.x - c.x, pt.y - c.y) <= 28 {
                return h
            }
        }
        if sr.insetBy(dx: -16, dy: -16).contains(pt) {
            return .move
        }
        return .none
    }

    @objc private func handlePan(_ gr: UIPanGestureRecognizer) {
        if isPinching { return }
        let pt = gr.location(in: self)
        switch gr.state {
        case .began:
            if case .selected = phase {
                let h = hitTestHandle(at: pt)
                if h != .none {
                    activeHandle = h
                    dragStartPoint = screenToBase(pt)
                    dragStartRect = currentBaseRect
                    return
                }
                // 選択枠の外側をドラッグ → 今の変形を確定して新しく囲み直す
                commitSelection()
            }
            phase = .marquee(start: pt, current: pt)
            updateMarqueeVisual(start: pt, current: pt)

        case .changed:
            switch phase {
            case .marquee(let start, _):
                phase = .marquee(start: start, current: pt)
                updateMarqueeVisual(start: start, current: pt)
            case .selected:
                applyDrag(to: screenToBase(pt))
            case .idle:
                break
            }

        case .ended, .cancelled:
            switch phase {
            case .marquee(let start, _):
                marqueeLayer.isHidden = true
                let rect = CGRect(
                    x: min(start.x, pt.x),
                    y: min(start.y, pt.y),
                    width: abs(pt.x - start.x),
                    height: abs(pt.y - start.y)
                )
                if rect.width >= 10 && rect.height >= 10 {
                    if isPlacingPaste {
                        beginPastePlacement(screenRect: rect)
                    } else {
                        beginSelection(screenRect: rect)
                    }
                } else {
                    phase = .idle
                }
            case .selected:
                activeHandle = .none
            case .idle:
                break
            }
        default:
            break
        }
    }

    private func updateMarqueeVisual(start: CGPoint, current: CGPoint) {
        let r = CGRect(
            x: min(start.x, current.x),
            y: min(start.y, current.y),
            width: abs(current.x - start.x),
            height: abs(current.y - start.y)
        )
        marqueeLayer.path = UIBezierPath(roundedRect: r, cornerRadius: 6).cgPath
        marqueeLayer.isHidden = false
    }

    private func beginSelection(screenRect: CGRect) {
        guard let cv = canvasView else { return }
        let p1 = screenToBase(CGPoint(x: screenRect.minX, y: screenRect.minY))
        let p2 = screenToBase(CGPoint(x: screenRect.maxX, y: screenRect.maxY))
        let selBaseRect = CGRect(
            x: min(p1.x, p2.x),
            y: min(p1.y, p2.y),
            width: abs(p2.x - p1.x),
            height: abs(p2.y - p1.y)
        )

        let full = cv.drawing
        var picked: [PKStroke] = []
        var kept: [PKStroke] = []
        for s in full.strokes {
            if s.renderBounds.intersects(selBaseRect) {
                picked.append(s)
            } else {
                kept.append(s)
            }
        }
        guard !picked.isEmpty else {
            hintLabel.text = "その範囲に線がありません"
            phase = .idle
            return
        }

        let pickedDrawing = PKDrawing(strokes: picked)
        let unionBounds = pickedDrawing.bounds
        guard !unionBounds.isNull, !unionBounds.isEmpty else {
            phase = .idle
            return
        }

        originalDrawing = full
        selectedStrokes = picked
        unselectedStrokes = kept
        originalBounds = unionBounds
        currentBaseRect = unionBounds

        let padded = unionBounds.insetBy(dx: -previewPad, dy: -previewPad)
        let renderScale = min(UIScreen.main.scale * max(cv.zoomScale, 1.0) * 1.5, 4.0)
        var rendered: UIImage?
        cv.traitCollection.performAsCurrent {
            rendered = pickedDrawing.image(from: padded, scale: renderScale)
        }
        previewImageView.image = rendered
        previewImageView.isHidden = false

        // 編集中は選択した線だけキャンバス側から隠す（確定で一括反映）
        cv.drawing = PKDrawing(strokes: kept)

        phase = .selected
        hintPill.isHidden = true
        updateSelectionVisuals()
    }

    private func applyDrag(to curBase: CGPoint) {
        let dx = curBase.x - dragStartPoint.x
        let dy = curBase.y - dragStartPoint.y
        let minSize: CGFloat = 18

        switch activeHandle {
        case .move:
            currentBaseRect = dragStartRect.offsetBy(dx: dx, dy: dy)

        case .bottomRight:
            let anchor = CGPoint(x: dragStartRect.minX, y: dragStartRect.minY)
            let scale = uniformScale(
                newW: curBase.x - anchor.x,
                newH: curBase.y - anchor.y,
                baseW: dragStartRect.width,
                baseH: dragStartRect.height,
                minSize: minSize
            )
            currentBaseRect = CGRect(
                x: anchor.x,
                y: anchor.y,
                width: dragStartRect.width * scale,
                height: dragStartRect.height * scale
            )

        case .bottomLeft:
            let anchor = CGPoint(x: dragStartRect.maxX, y: dragStartRect.minY)
            let scale = uniformScale(
                newW: anchor.x - curBase.x,
                newH: curBase.y - anchor.y,
                baseW: dragStartRect.width,
                baseH: dragStartRect.height,
                minSize: minSize
            )
            let w = dragStartRect.width * scale
            let h = dragStartRect.height * scale
            currentBaseRect = CGRect(x: anchor.x - w, y: anchor.y, width: w, height: h)

        case .topRight:
            let anchor = CGPoint(x: dragStartRect.minX, y: dragStartRect.maxY)
            let scale = uniformScale(
                newW: curBase.x - anchor.x,
                newH: anchor.y - curBase.y,
                baseW: dragStartRect.width,
                baseH: dragStartRect.height,
                minSize: minSize
            )
            let w = dragStartRect.width * scale
            let h = dragStartRect.height * scale
            currentBaseRect = CGRect(x: anchor.x, y: anchor.y - h, width: w, height: h)

        case .topLeft:
            let anchor = CGPoint(x: dragStartRect.maxX, y: dragStartRect.maxY)
            let scale = uniformScale(
                newW: anchor.x - curBase.x,
                newH: anchor.y - curBase.y,
                baseW: dragStartRect.width,
                baseH: dragStartRect.height,
                minSize: minSize
            )
            let w = dragStartRect.width * scale
            let h = dragStartRect.height * scale
            currentBaseRect = CGRect(x: anchor.x - w, y: anchor.y - h, width: w, height: h)

        case .none:
            return
        }
        updateSelectionVisuals()
    }

    private func uniformScale(newW: CGFloat, newH: CGFloat, baseW: CGFloat, baseH: CGFloat, minSize: CGFloat) -> CGFloat {
        let sx = max(newW, minSize) / max(baseW, 1)
        let sy = max(newH, minSize) / max(baseH, 1)
        let chosen = abs(sx - 1) >= abs(sy - 1) ? sx : sy
        let minScale = max(minSize / max(min(baseW, baseH), 1), 0.12)
        return max(minScale, min(chosen, 8.0))
    }

    private func updateSelectionVisuals() {
        let sr = baseRectToScreen(currentBaseRect)
        let sx = currentBaseRect.width / max(originalBounds.width, 0.001)
        let sy = currentBaseRect.height / max(originalBounds.height, 0.001)
        let z = max(canvasView?.zoomScale ?? 1.0, 0.2)
        let padX = previewPad * sx * z
        let padY = previewPad * sy * z

        previewImageView.frame = CGRect(
            x: sr.minX - padX,
            y: sr.minY - padY,
            width: sr.width + padX * 2,
            height: sr.height + padY * 2
        )

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        selectionBorderLayer.path = UIBezierPath(roundedRect: sr.insetBy(dx: -4, dy: -4), cornerRadius: 6).cgPath
        selectionBorderLayer.isHidden = false
        CATransaction.commit()

        let pts = [
            CGPoint(x: sr.minX - 4, y: sr.minY - 4),
            CGPoint(x: sr.maxX + 4, y: sr.minY - 4),
            CGPoint(x: sr.minX - 4, y: sr.maxY + 4),
            CGPoint(x: sr.maxX + 4, y: sr.maxY + 4)
        ]
        for (i, hv) in handleViews.enumerated() {
            hv.center = pts[i]
            hv.isHidden = false
        }

        let barSize = actionBar.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        var barY = sr.minY - barSize.height - 18
        if barY < 10 {
            barY = sr.maxY + 18
        }
        if barY + barSize.height > bounds.height - 10 {
            barY = max(10, bounds.height - barSize.height - 10)
        }
        let barW = min(barSize.width, max(bounds.width - 16, 120))
        let barX = max(8, min(sr.midX - barW / 2, bounds.width - barW - 8))
        actionBar.frame = CGRect(x: barX, y: barY, width: barW, height: max(barSize.height, 42))
        syncActionBarAppearance()
        actionBar.isHidden = false
    }

    private func scaleSelection(factor: CGFloat) {
        guard case .selected = phase else { return }
        let cx = currentBaseRect.midX
        let cy = currentBaseRect.midY
        let newW = max(20, min(currentBaseRect.width * factor, originalBounds.width * 8.0))
        let ratio = newW / max(currentBaseRect.width, 0.001)
        let newH = currentBaseRect.height * ratio
        currentBaseRect = CGRect(x: cx - newW / 2, y: cy - newH / 2, width: newW, height: newH)
        updateSelectionVisuals()
    }

    private func commitSelection() {
        guard let cv = canvasView else { return }
        let wasPaste = didPasteFromClipboard
        let b = originalBounds
        let d = currentBaseRect
        let sx = d.width / max(b.width, 0.001)
        let sy = d.height / max(b.height, 0.001)
        let t = CGAffineTransform(translationX: -b.minX, y: -b.minY)
            .concatenating(CGAffineTransform(scaleX: sx, y: sy))
            .concatenating(CGAffineTransform(translationX: d.minX, y: d.minY))

        var updated = unselectedStrokes
        for stroke in selectedStrokes {
            var s = stroke
            s.transform = s.transform.concatenating(t)
            updated.append(s)
        }
        let finalDrawing = PKDrawing(strokes: updated)
        let prev = originalDrawing ?? cv.drawing
        CanvasController.applyDrawingWithUndo(
            finalDrawing,
            previousDrawing: prev,
            on: cv,
            actionName: "範囲選択・貼付",
            onChange: onCommitDrawing
        )
        resetToIdle()
        if wasPaste {
            onPasteCommitted?()
        }
    }

    @objc private func handlePinch(_ gr: UIPinchGestureRecognizer) {
        guard case .selected = phase else { return }
        let midBase = screenToBase(gr.location(in: self))

        switch gr.state {
        case .began:
            isPinching = true
            pinchDidScale = false
            activeHandle = .none
            pinchStartRect = currentBaseRect
            pinchStartMidBase = midBase

        case .changed:
            guard isPinching, originalBounds.width > 0.001, originalBounds.height > 0.001 else { return }
            if abs(gr.scale - 1.0) > 0.03 {
                pinchDidScale = true
            }
            // 実際に拡大縮小が始まるまでは枠を一切動かさない（2本指スクロール時の微揺れ防止）。
            guard pinchDidScale else { return }
            let rawW = pinchStartRect.width * gr.scale
            let minW = max(18, originalBounds.width * 0.12)
            let maxW = max(minW, originalBounds.width * 8.0)
            let clampedW = max(minW, min(rawW, maxW))
            let ratio = clampedW / max(pinchStartRect.width, 0.001)
            let newW = pinchStartRect.width * ratio
            let newH = pinchStartRect.height * ratio

            let dx = midBase.x - pinchStartMidBase.x
            let dy = midBase.y - pinchStartMidBase.y
            let cx = pinchStartRect.midX + dx
            let cy = pinchStartRect.midY + dy
            currentBaseRect = CGRect(x: cx - newW / 2, y: cy - newH / 2, width: newW, height: newH)
            updateSelectionVisuals()

        case .ended, .cancelled, .failed:
            isPinching = false
            pinchDidScale = false

        default:
            break
        }
    }

    /// 範囲選択モード中の2本指スクロール。1本指は囲み・移動用のため、2本指だけを
    /// スクロールに割り当てる。キャンバスは変形モード中タッチ無効なので、
    /// contentOffset を直接動かす（scrollViewDidScroll 経由で下地も追従する）。
    @objc private func handleTwoFingerPan(_ gr: UIPanGestureRecognizer) {
        guard let cv = canvasView else { return }
        let pt = gr.location(in: self)
        switch gr.state {
        case .began:
            twoFingerLastPoint = pt
        case .changed:
            // ピンチで実際に拡大縮小している間はピンチ側に任せる。
            if isPinching && pinchDidScale { return }
            let dx = pt.x - twoFingerLastPoint.x
            let dy = pt.y - twoFingerLastPoint.y
            twoFingerLastPoint = pt
            guard dx != 0 || dy != 0 else { return }
            let inset = cv.adjustedContentInset
            let minX = -inset.left
            let minY = -inset.top
            let maxX = max(minX, cv.contentSize.width - cv.bounds.width + inset.right)
            let maxY = max(minY, cv.contentSize.height - cv.bounds.height + inset.bottom)
            let next = CGPoint(
                x: min(max(minX, cv.contentOffset.x - dx), maxX),
                y: min(max(minY, cv.contentOffset.y - dy), maxY)
            )
            if next != cv.contentOffset {
                cv.setContentOffset(next, animated: false)
                // 選択枠は元座標で持っているため、スクロールに合わせて描画し直す。
                if case .selected = phase {
                    updateSelectionVisuals()
                }
            }
        default:
            break
        }
    }

    private func beginPastePlacement(screenRect: CGRect) {
        guard let cv = canvasView, StrokeClipboard.shared.hasContent else {
            resetToIdle(message: "コピー中の線がありません")
            return
        }
        let p1 = screenToBase(CGPoint(x: screenRect.minX, y: screenRect.minY))
        let p2 = screenToBase(CGPoint(x: screenRect.maxX, y: screenRect.maxY))
        let targetBaseRect = CGRect(
            x: min(p1.x, p2.x),
            y: min(p1.y, p2.y),
            width: max(abs(p2.x - p1.x), 18),
            height: max(abs(p2.y - p1.y), 18)
        )

        var copied = StrokeClipboard.shared.strokes
        let srcBounds = StrokeClipboard.shared.sourceBounds
        guard !copied.isEmpty, !srcBounds.isNull, !srcBounds.isEmpty else {
            resetToIdle()
            return
        }
        didPasteFromClipboard = true

        // 白背景（PDF・ライトモード）に白インクを貼ると消えてしまうため自動で黒インクへ変換
        if cv.traitCollection.userInterfaceStyle == .light {
            copied = StrokeClipboard.flipMonochromeStrokes(copied, onlyWhiteToBlack: true)
        }

        // 指定した枠内に縦横比を保って中央フィット
        let scale = min(
            targetBaseRect.width / max(srcBounds.width, 0.001),
            targetBaseRect.height / max(srcBounds.height, 0.001)
        )
        let fitW = srcBounds.width * scale
        let fitH = srcBounds.height * scale
        let fitRect = CGRect(
            x: targetBaseRect.midX - fitW / 2,
            y: targetBaseRect.midY - fitH / 2,
            width: fitW,
            height: fitH
        )

        let full = cv.drawing
        originalDrawing = full
        unselectedStrokes = full.strokes
        selectedStrokes = copied
        originalBounds = srcBounds
        currentBaseRect = fitRect
        isPlacingPaste = false
        updatePasteButtonUI()

        let pickedDrawing = PKDrawing(strokes: copied)
        let padded = srcBounds.insetBy(dx: -previewPad, dy: -previewPad)
        let renderScale = min(UIScreen.main.scale * max(cv.zoomScale, 1.0) * 1.5, 4.0)
        var rendered: UIImage?
        cv.traitCollection.performAsCurrent {
            rendered = pickedDrawing.image(from: padded, scale: renderScale)
        }
        previewImageView.image = rendered
        previewImageView.isHidden = false

        phase = .selected
        hintPill.isHidden = true
        updateSelectionVisuals()
    }

    func enterPasteMode() {
        guard StrokeClipboard.shared.hasContent else {
            resetToIdle(message: "先に「全コピー」を押してください")
            return
        }
        if case .selected = phase {
            commitSelection()
        }
        isPlacingPaste = true
        hintPill.isHidden = false
        hintLabel.text = "貼る範囲をドラッグ"
        updatePasteButtonUI()
        setNeedsLayout()
    }

    private func renderPreviewImage(for strokes: [PKStroke], bounds: CGRect, on cv: PKCanvasView) {
        let pickedDrawing = PKDrawing(strokes: strokes)
        let padded = bounds.insetBy(dx: -previewPad, dy: -previewPad)
        let renderScale = min(UIScreen.main.scale * max(cv.zoomScale, 1.0) * 1.5, 4.0)
        var rendered: UIImage?
        cv.traitCollection.performAsCurrent {
            rendered = pickedDrawing.image(from: padded, scale: renderScale)
        }
        previewImageView.image = rendered
        previewImageView.isHidden = false
    }

    @objc private func tapSelectAll() {
        guard let cv = canvasView else { return }
        let full = cv.drawing
        let allStrokes = full.strokes
        let unionBounds = full.bounds
        guard !allStrokes.isEmpty, !unionBounds.isNull, !unionBounds.isEmpty else {
            hintLabel.text = "このノートに線がありません"
            setNeedsLayout()
            return
        }
        isPlacingPaste = false
        updatePasteButtonUI()
        originalDrawing = full
        selectedStrokes = allStrokes
        unselectedStrokes = []
        originalBounds = unionBounds
        currentBaseRect = unionBounds
        renderPreviewImage(for: allStrokes, bounds: unionBounds, on: cv)
        cv.drawing = PKDrawing()
        phase = .selected
        hintPill.isHidden = true
        updateSelectionVisuals()
    }

    @objc private func tapFlipInk() {
        guard case .selected = phase, let cv = canvasView, !selectedStrokes.isEmpty else { return }
        selectedStrokes = StrokeClipboard.flipMonochromeStrokes(selectedStrokes, onlyWhiteToBlack: false)
        renderPreviewImage(for: selectedStrokes, bounds: originalBounds, on: cv)
    }

    @objc private func tapPasteMode() {
        guard StrokeClipboard.shared.hasContent else { return }
        isPlacingPaste.toggle()
        hintLabel.text = isPlacingPaste ? "貼る範囲をドラッグ" : "囲んで選択"
        updatePasteButtonUI()
        setNeedsLayout()
    }

    @objc private func tapCopy() {
        guard case .selected = phase, !selectedStrokes.isEmpty else { return }
        StrokeClipboard.shared.copy(strokes: selectedStrokes, bounds: originalBounds)
        onClipboardUpdated?()
        // 元の位置の線はそのまま残し、コピー完了メッセージを表示してすぐ貼付できる状態へ
        restoreOriginalIfNeeded()
        hintLabel.text = "コピー完了！ 貼る先で「貼付」"
        updatePasteButtonUI()
        setNeedsLayout()
    }

    @objc private func tapShrink() { scaleSelection(factor: 0.85) }
    @objc private func tapGrow() { scaleSelection(factor: 1.15) }

    @objc private func tapDelete() {
        guard let cv = canvasView else { return }
        let wasPaste = didPasteFromClipboard
        let finalDrawing = PKDrawing(strokes: unselectedStrokes)
        let prev = originalDrawing ?? cv.drawing
        CanvasController.applyDrawingWithUndo(
            finalDrawing,
            previousDrawing: prev,
            on: cv,
            actionName: "削除",
            onChange: onCommitDrawing
        )
        resetToIdle()
        if wasPaste {
            onPasteAborted?()
        }
    }

    @objc private func tapCancel() {
        let wasPaste = didPasteFromClipboard
        restoreOriginalIfNeeded()
        if wasPaste {
            onPasteAborted?()
        }
    }
    // 「確定」したら範囲選択モード自体も抜ける（もう一度範囲選択したいときは
    // ツールバーの「範囲選択」から入り直す）。
    @objc private func tapCommit() {
        commitSelection()
        onExitRequest?()
    }
    @objc private func tapExit() { onExitRequest?() }
}

extension StrokeTransformOverlayView: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        var v = touch.view
        while let cur = v, cur !== self {
            if cur is UIControl || cur === hintPill || cur === actionBar {
                return false
            }
            v = cur.superview
        }
        return true
    }

    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer is UIPinchGestureRecognizer {
            if case .selected = phase { return true }
            return false
        }
        return true
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        // 2本指スクロールとピンチのみ同時認識させる（1本指の囲み選択とは競合させない）。
        let isTwoFingerAndPinch =
            (gestureRecognizer === twoFingerPan && otherGestureRecognizer === pinchGesture) ||
            (gestureRecognizer === pinchGesture && otherGestureRecognizer === twoFingerPan)
        return isTwoFingerAndPinch
    }
}

// MARK: - 計算ノート（スプリット側）

struct NoteCanvasRepresentable: UIViewRepresentable {
    let noteID: UUID
    let initialDrawing: PKDrawing
    let paperStyle: PaperStyle
    let isDarkPaper: Bool
    let canvasHeight: CGFloat
    var fixedPaperSize: CGSize? = nil
    let screenshot: UIImage?
    let pdfDocument: PDFDocument?
    let pdfDisplayMode: PDFDisplayMode
    let pdfCurrentPage: Int
    let pdfCanonicalWidth: CGFloat?
    let drawingPolicy: PKCanvasViewDrawingPolicy
    var topContentInset: CGFloat = 0
    let isTransformMode: Bool
    let pasteRequestToken: Int
    var lastConsumedPasteToken: Int = 0
    let controller: CanvasController
    let onDrawingChange: (PKDrawing) -> Void
    let onExitTransform: () -> Void
    let onClipboardUpdated: () -> Void
    /// 貼付要求を受け取ってモードへ入ったときに呼ばれる（トークンを消費済みに進める）。
    var onPasteConsumed: ((Int) -> Void)? = nil
    /// クリップボードからの貼付が確定したときに呼ばれる。未設定の場合は何もしない。
    var onPasteCommitted: (() -> Void)? = nil
    /// 貼付プレビューが取消・削除されたときに呼ばれる。
    var onPasteAborted: (() -> Void)? = nil
    let onCanonicalWidthEstablished: (CGFloat) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> NoteCanvasHostView {
        let host = NoteCanvasHostView(frame: .zero)
        let canvas = host.canvasView

        host.isDarkPaper = isDarkPaper
        canvas.drawingPolicy = drawingPolicy
        canvas.drawing = initialDrawing
        host.resetPDFStrokeGuard()
        canvas.delegate = context.coordinator

        host.paperStyle = paperStyle
        host.preferredTopInset = topContentInset
        host.fixedPaperSize = fixedPaperSize
        host.screenshot = screenshot
        host.pdfDisplayMode = pdfDisplayMode
        host.pdfCurrentPage = pdfCurrentPage
        host.pdfCanonicalWidth = pdfCanonicalWidth
        host.onCanonicalWidthEstablished = { [weak coordinator = context.coordinator] w in
            coordinator?.parent.onCanonicalWidthEstablished(w)
        }
        host.pdfDocument = pdfDocument
        host.canvasHeight = canvasHeight
        host.transformOverlay.onCommitDrawing = { [weak coordinator = context.coordinator] d in
            coordinator?.parent.onDrawingChange(d)
        }
        host.transformOverlay.onPasteCommitted = { [weak coordinator = context.coordinator] in
            coordinator?.parent.onPasteCommitted?()
        }
        host.transformOverlay.onPasteAborted = { [weak coordinator = context.coordinator] in
            coordinator?.parent.onPasteAborted?()
        }
        host.transformOverlay.onExitRequest = { [weak coordinator = context.coordinator] in
            coordinator?.parent.onExitTransform()
        }
        host.transformOverlay.onClipboardUpdated = { [weak coordinator = context.coordinator] in
            coordinator?.parent.onClipboardUpdated()
        }
        host.isTransformMode = isTransformMode
        if isTransformMode && pasteRequestToken > lastConsumedPasteToken {
            let token = pasteRequestToken
            context.coordinator.lastPasteToken = token
            DispatchQueue.main.async { [weak host, weak coordinator = context.coordinator] in
                coordinator?.parent.onPasteConsumed?(token)
                host?.transformOverlay.enterPasteMode()
            }
        }
        canvas.panGestureRecognizer.minimumNumberOfTouches = (drawingPolicy == .anyInput) ? 2 : 1

        canvas.onWindowChange = { [weak coordinator = context.coordinator] in
            guard let coordinator = coordinator else { return }
            DispatchQueue.main.async {
                coordinator.windowDidChange()
            }
        }

        context.coordinator.hostView = host
        context.coordinator.canvasView = canvas
        controller.canvasView = canvas
        controller.onDrawingReplaced = { [weak coordinator = context.coordinator] d in
            coordinator?.parent.onDrawingChange(d)
        }
        CanvasToolPicker.shared.updateColorUserInterfaceStyle(isDark: isDarkPaper)
        CanvasToolPicker.shared.setActive(canvas)
        return host
    }

    func updateUIView(_ host: NoteCanvasHostView, context: Context) {
        context.coordinator.parent = self

        if host.isDarkPaper != isDarkPaper {
            host.isDarkPaper = isDarkPaper
            CanvasToolPicker.shared.updateColorUserInterfaceStyle(isDark: isDarkPaper)
        }
        if host.paperStyle != paperStyle {
            host.paperStyle = paperStyle
        }
        if host.screenshot !== screenshot {
            host.screenshot = screenshot
        }
        if host.pdfDisplayMode != pdfDisplayMode {
            host.pdfDisplayMode = pdfDisplayMode
        }
        if host.pdfCurrentPage != pdfCurrentPage {
            host.pdfCurrentPage = pdfCurrentPage
        }
        if let fixed = pdfCanonicalWidth, fixed > 100, host.pdfCanonicalWidth != fixed {
            host.pdfCanonicalWidth = fixed
        }
        host.onCanonicalWidthEstablished = { [weak coordinator = context.coordinator] w in
            coordinator?.parent.onCanonicalWidthEstablished(w)
        }
        if host.pdfDocument !== pdfDocument {
            host.pdfDocument = pdfDocument
        }
        if host.canvasHeight != canvasHeight {
            host.canvasHeight = canvasHeight
        }
        if abs(host.preferredTopInset - topContentInset) > 0.5 {
            host.preferredTopInset = topContentInset
        }
        if host.fixedPaperSize != fixedPaperSize {
            host.fixedPaperSize = fixedPaperSize
        }
        if fixedPaperSize == nil {
            let targetInset = UIEdgeInsets(top: topContentInset, left: 0, bottom: 0, right: 0)
            if host.canvasView.contentInset != targetInset {
                let wasAtTop = host.canvasView.contentOffset.y <= -host.canvasView.contentInset.top + 2
                host.canvasView.contentInset = targetInset
                host.canvasView.scrollIndicatorInsets = targetInset
                if wasAtTop {
                    host.canvasView.contentOffset = CGPoint(x: host.canvasView.contentOffset.x, y: -targetInset.top)
                }
            }
        }
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            host.canvasView.topEdgeEffect.style = .hard
            host.canvasView.topEdgeEffect.isHidden = false
        }
        #endif
        host.transformOverlay.onCommitDrawing = { [weak coordinator = context.coordinator] d in
            coordinator?.parent.onDrawingChange(d)
        }
        host.transformOverlay.onPasteCommitted = { [weak coordinator = context.coordinator] in
            coordinator?.parent.onPasteCommitted?()
        }
        host.transformOverlay.onPasteAborted = { [weak coordinator = context.coordinator] in
            coordinator?.parent.onPasteAborted?()
        }
        host.transformOverlay.onExitRequest = { [weak coordinator = context.coordinator] in
            coordinator?.parent.onExitTransform()
        }
        host.transformOverlay.onClipboardUpdated = { [weak coordinator = context.coordinator] in
            coordinator?.parent.onClipboardUpdated()
        }
        if host.isTransformMode != isTransformMode {
            host.isTransformMode = isTransformMode
        }
        // トークンは単調増加のまま消費済み番号（lastConsumedPasteToken）だけ進める。
        // 0に戻すと Coordinator の lastPasteToken と衝突して2回目の貼付が発火しないため。
        if isTransformMode && pasteRequestToken > lastConsumedPasteToken && pasteRequestToken != context.coordinator.lastPasteToken {
            let token = pasteRequestToken
            context.coordinator.lastPasteToken = token
            DispatchQueue.main.async { [weak host, weak coordinator = context.coordinator] in
                coordinator?.parent.onPasteConsumed?(token)
                host?.transformOverlay.enterPasteMode()
            }
        }

        let canvas = host.canvasView
        if canvas.drawingPolicy != drawingPolicy {
            canvas.drawingPolicy = drawingPolicy
            canvas.panGestureRecognizer.minimumNumberOfTouches = (drawingPolicy == .anyInput) ? 2 : 1
        }

        controller.canvasView = canvas
        controller.onDrawingReplaced = { [weak coordinator = context.coordinator] d in
            coordinator?.parent.onDrawingChange(d)
        }
        CanvasToolPicker.shared.setActive(canvas)
    }

    static func dismantleUIView(_ host: NoteCanvasHostView, coordinator: Coordinator) {
        host.transformOverlay.restoreOriginalIfNeeded()
        host.canvasView.delegate = nil
        host.canvasView.onWindowChange = nil
        CanvasToolPicker.shared.deactivate(host.canvasView)
    }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: NoteCanvasRepresentable
        weak var hostView: NoteCanvasHostView?
        weak var canvasView: PencilCanvasView?
        var lastPasteToken: Int = 0

        init(_ parent: NoteCanvasRepresentable) {
            self.parent = parent
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            guard let host = hostView else {
                parent.onDrawingChange(canvasView.drawing)
                return
            }
            if host.isApplyingPDFInkGuard { return }
            if host.pdfDocument != nil {
                _ = host.enforcePDFPageBoundsOnNewStrokes()
            } else {
                host.ensureContentCoversViewportAfterZoom(forcePattern: false)
            }
            parent.onDrawingChange(canvasView.drawing)
        }

        func canvasViewDidBeginUsingTool(_ canvasView: PKCanvasView) {
            CanvasToolPicker.shared.refresh()
        }

        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            if hostView?.fixedPaperSize != nil {
                hostView?.updateDeskOverlay()
            } else if hostView?.pdfDocument != nil && hostView?.pdfDisplayMode == .continuous {
                hostView?.syncUnderlayLayout(forcePattern: false)
            }
        }

        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            if hostView?.fixedPaperSize != nil {
                // ピンチ中は contentInset / patternImage を再生成せず枠マスクだけ 120Hz 追従させる
                hostView?.updateDeskOverlay()
            } else {
                hostView?.syncUnderlayLayout(forcePattern: false)
            }
        }

        func scrollViewDidEndZooming(_ scrollView: UIScrollView, with view: UIView?, atScale scale: CGFloat) {
            hostView?.ensureContentCoversViewportAfterZoom(forcePattern: true)
        }

        func windowDidChange() {
            guard let canvas = canvasView, canvas.window != nil else { return }
            if parent.controller.canvasView === canvas {
                CanvasToolPicker.shared.refresh()
            }
        }
    }
}

// MARK: - オーバーレイ用の透過キャンバス

struct OverlayCanvasRepresentable: UIViewRepresentable {
    let noteID: UUID
    let initialDrawing: PKDrawing
    let isDarkPaper: Bool
    let drawingPolicy: PKCanvasViewDrawingPolicy
    let allowsInteraction: Bool
    let controller: CanvasController
    let onDrawingChange: (PKDrawing) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> PencilCanvasView {
        let canvas = PencilCanvasView(frame: .zero)
        canvas.overrideUserInterfaceStyle = isDarkPaper ? .dark : .light
        canvas.isOpaque = false
        canvas.backgroundColor = .clear
        canvas.isScrollEnabled = false
        canvas.contentInsetAdjustmentBehavior = .never
        canvas.drawingPolicy = drawingPolicy
        canvas.drawing = initialDrawing
        canvas.isUserInteractionEnabled = allowsInteraction
        canvas.delegate = context.coordinator
        canvas.onWindowChange = { [weak coordinator = context.coordinator] in
            guard let coordinator = coordinator else { return }
            DispatchQueue.main.async {
                coordinator.windowDidChange()
            }
        }

        context.coordinator.canvasView = canvas
        controller.canvasView = canvas
        if allowsInteraction {
            CanvasToolPicker.shared.updateColorUserInterfaceStyle(isDark: isDarkPaper)
            CanvasToolPicker.shared.setActive(canvas)
        }
        return canvas
    }

    func updateUIView(_ canvas: PencilCanvasView, context: Context) {
        context.coordinator.parent = self

        let style: UIUserInterfaceStyle = isDarkPaper ? .dark : .light
        if canvas.overrideUserInterfaceStyle != style {
            canvas.overrideUserInterfaceStyle = style
            if allowsInteraction {
                CanvasToolPicker.shared.updateColorUserInterfaceStyle(isDark: isDarkPaper)
            }
        }
        if canvas.drawingPolicy != drawingPolicy {
            canvas.drawingPolicy = drawingPolicy
        }
        if canvas.isUserInteractionEnabled != allowsInteraction {
            canvas.isUserInteractionEnabled = allowsInteraction
        }

        controller.canvasView = canvas
        context.coordinator.syncToolPicker()
    }

    static func dismantleUIView(_ canvas: PencilCanvasView, coordinator: Coordinator) {
        canvas.delegate = nil
        canvas.onWindowChange = nil
        CanvasToolPicker.shared.deactivate(canvas)
    }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: OverlayCanvasRepresentable
        weak var canvasView: PencilCanvasView?

        init(_ parent: OverlayCanvasRepresentable) {
            self.parent = parent
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            parent.onDrawingChange(canvasView.drawing)
        }

        func canvasViewDidBeginUsingTool(_ canvasView: PKCanvasView) {
            if parent.allowsInteraction {
                CanvasToolPicker.shared.refresh()
            }
        }

        func syncToolPicker() {
            guard let canvas = canvasView else { return }
            if parent.allowsInteraction {
                CanvasToolPicker.shared.setActive(canvas)
            } else {
                CanvasToolPicker.shared.deactivate(canvas)
            }
        }

        func windowDidChange() {
            guard let canvas = canvasView, canvas.window != nil else { return }
            if parent.allowsInteraction && parent.controller.canvasView === canvas {
                CanvasToolPicker.shared.refresh()
            }
        }
    }
}
