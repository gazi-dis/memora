import SwiftUI
import AppKit
import CoreImage
import UniformTypeIdentifiers

enum ImageAnnotationTool: String, CaseIterable, Identifiable {
    case pen
    case highlighter
    case arrow
    case rect
    case ellipse
    case text
    case blur
    case crop

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .pen: return "pencil.tip"
        case .highlighter: return "highlighter"
        case .arrow: return "arrow.up.right"
        case .rect: return "rectangle"
        case .ellipse: return "circle"
        case .text: return "textformat"
        case .blur: return "eye.slash"
        case .crop: return "crop"
        }
    }

    var l10nKey: String {
        "editor.tool.\(rawValue)"
    }
}

struct ImageAnnotation: Identifiable {
    let id = UUID()
    let tool: ImageAnnotationTool
    let color: NSColor
    let lineWidth: CGFloat
    var points: [CGPoint] // Normalized 0..1 coordinates
    var text: String?
}

struct ImageEditorView: View {
    let item: HistoryItem

    @ObservedObject private var l10n = LocalizationManager.shared
    @State private var workingImage: NSImage
    @State private var selectedTool: ImageAnnotationTool = .arrow
    @State private var selectedColor: Color = .red
    @State private var strokeWidth: CGFloat = 4.0
    @State private var annotations: [ImageAnnotation] = []
    @State private var currentAnnotation: ImageAnnotation?
    @State private var pendingTextPoint: CGPoint?
    @State private var annotationText: String = ""
    @State private var cropRectNormalized: CGRect?
    @State private var statusMessage: String?

    private let palette: [Color] = [.red, .orange, .yellow, .green, .blue, .purple, .white, .black]

    init(item: HistoryItem) {
        self.item = item
        let loaded = HistoryStore.shared.loadImage(for: item) ?? NSImage(size: NSSize(width: 800, height: 600))
        self._workingImage = State(initialValue: loaded)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Tool Toolbar
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ImageAnnotationTool.allCases) { tool in
                        Button {
                            selectedTool = tool
                            if tool != .crop {
                                cropRectNormalized = nil
                            }
                        } label: {
                            VStack(spacing: 2) {
                                Image(systemName: tool.iconName)
                                    .font(.system(size: 13))
                                Text(l10n.t(tool.l10nKey))
                                    .font(.system(size: 10))
                            }
                            .frame(minWidth: 52, minHeight: 38)
                            .background(selectedTool == tool ? Color.accentColor.opacity(0.22) : Color.clear)
                            .foregroundColor(selectedTool == tool ? .accentColor : .primary)
                            .cornerRadius(7)
                        }
                        .buttonStyle(.plain)
                    }

                    Divider().frame(height: 28)

                    // Color Palette
                    HStack(spacing: 5) {
                        ForEach(palette, id: \.self) { color in
                            Circle()
                                .fill(color)
                                .frame(width: 16, height: 16)
                                .overlay(
                                    Circle()
                                        .stroke(Color.primary.opacity(selectedColor == color ? 0.9 : 0.2), lineWidth: selectedColor == color ? 2 : 1)
                                )
                                .onTapGesture {
                                    selectedColor = color
                                }
                        }
                    }

                    Divider().frame(height: 28)

                    HStack(spacing: 4) {
                        Text(l10n.t("editor.strokeWidth"))
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        Slider(value: $strokeWidth, in: 2...14, step: 1)
                            .frame(width: 75)
                    }

                    Divider().frame(height: 28)

                    Button {
                        if !annotations.isEmpty {
                            annotations.removeLast()
                        }
                    } label: {
                        Label(l10n.t("editor.undo"), systemImage: "arrow.uturn.backward")
                    }
                    .disabled(annotations.isEmpty)

                    Button {
                        annotations.removeAll()
                        cropRectNormalized = nil
                    } label: {
                        Label(l10n.t("editor.clear"), systemImage: "trash")
                    }
                    .disabled(annotations.isEmpty && cropRectNormalized == nil)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .background(Color(NSColor.windowBackgroundColor))

            Divider()

            // Crop confirmation bar if active
            if selectedTool == .crop, let cropRect = cropRectNormalized, cropRect.width > 0.02, cropRect.height > 0.02 {
                HStack {
                    Text("\(Int(cropRect.width * workingImage.size.width)) × \(Int(cropRect.height * workingImage.size.height))")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(.secondary)
                    Spacer()
                    Button(l10n.t("editor.cancelCrop")) {
                        cropRectNormalized = nil
                    }
                    Button(l10n.t("editor.applyCrop")) {
                        applyCrop(cropRect)
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Color.accentColor.opacity(0.08))
                Divider()
            }

            // Text input bar if placing text
            if pendingTextPoint != nil {
                HStack(spacing: 8) {
                    TextField(l10n.t("editor.enterText"), text: $annotationText)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { commitPendingText() }
                    Button("OK") { commitPendingText() }
                        .buttonStyle(.borderedProminent)
                    Button(l10n.t("editor.cancelCrop")) {
                        pendingTextPoint = nil
                        annotationText = ""
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Color(NSColor.controlBackgroundColor))
                Divider()
            }

            // Canvas Area
            GeometryReader { geo in
                let fitRect = aspectFitRect(imageSize: workingImage.size, containerSize: geo.size.insetBy(dx: 24, dy: 24))
                ZStack {
                    Color(NSColor.underPageBackgroundColor)

                    ZStack {
                        Image(nsImage: workingImage)
                            .resizable()
                            .frame(width: fitRect.width, height: fitRect.height)

                        Canvas { context, size in
                            for ann in annotations {
                                drawAnnotation(ann, in: &context, size: size)
                            }
                            if let current = currentAnnotation {
                                drawAnnotation(current, in: &context, size: size)
                            }
                            if let crop = cropRectNormalized {
                                let rect = CGRect(
                                    x: crop.origin.x * size.width,
                                    y: crop.origin.y * size.height,
                                    width: crop.width * size.width,
                                    height: crop.height * size.height
                                )
                                context.stroke(
                                    Path(rect),
                                    with: .color(.white),
                                    style: StrokeStyle(lineWidth: 2, dash: [6, 4])
                                )
                            }
                        }
                        .frame(width: fitRect.width, height: fitRect.height)
                    }
                    .frame(width: fitRect.width, height: fitRect.height)
                    .shadow(color: .black.opacity(0.25), radius: 8, y: 3)
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                handleDragChanged(value, in: fitRect.size)
                            }
                            .onEnded { value in
                                handleDragEnded(value, in: fitRect.size)
                            }
                    )
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            Divider()

            // Bottom Action Bar
            HStack(spacing: 12) {
                Text("\(Int(workingImage.size.width)) × \(Int(workingImage.size.height)) px")
                    .font(.system(size: 11.5))
                    .foregroundColor(.secondary)

                if let msg = statusMessage {
                    Text(msg)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.green)
                }

                Spacer()

                Button(l10n.t("editor.exportPNG")) {
                    exportPNG()
                }

                Button(l10n.t("editor.saveChanges")) {
                    let rendered = renderFinalImage()
                    workingImage = rendered
                    annotations.removeAll()
                    HistoryStore.shared.updateImageItem(item, newImage: rendered)
                    showStatus(l10n.t("editor.savedBanner"))
                }

                Button(l10n.t("editor.copyToClipboard")) {
                    let rendered = renderFinalImage()
                    HistoryStore.shared.copyImageToPasteboard(rendered)
                    showStatus(l10n.t("editor.copiedBanner"))
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    // MARK: - Gesture Handling

    private func normalize(_ point: CGPoint, in size: CGSize) -> CGPoint {
        guard size.width > 0, size.height > 0 else { return .zero }
        return CGPoint(
            x: min(max(point.x / size.width, 0), 1),
            y: min(max(point.y / size.height, 0), 1)
        )
    }

    private func handleDragChanged(_ value: DragGesture.Value, in size: CGSize) {
        let start = normalize(value.startLocation, in: size)
        let current = normalize(value.location, in: size)

        if selectedTool == .text {
            return
        }

        if selectedTool == .crop {
            cropRectNormalized = CGRect(
                x: min(start.x, current.x),
                y: min(start.y, current.y),
                width: abs(current.x - start.x),
                height: abs(current.y - start.y)
            )
            return
        }

        let nsColor = NSColor(selectedColor)
        if currentAnnotation == nil {
            currentAnnotation = ImageAnnotation(
                tool: selectedTool,
                color: nsColor,
                lineWidth: strokeWidth,
                points: [start, current]
            )
        } else if selectedTool == .pen || selectedTool == .highlighter {
            currentAnnotation?.points.append(current)
        } else {
            if let first = currentAnnotation?.points.first {
                currentAnnotation?.points = [first, current]
            }
        }
    }

    private func handleDragEnded(_ value: DragGesture.Value, in size: CGSize) {
        if selectedTool == .text {
            pendingTextPoint = normalize(value.location, in: size)
            annotationText = ""
            return
        }

        if selectedTool == .crop {
            return
        }

        if let finished = currentAnnotation {
            annotations.append(finished)
            currentAnnotation = nil
        }
    }

    private func commitPendingText() {
        guard let pt = pendingTextPoint,
              !annotationText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            pendingTextPoint = nil
            return
        }
        let ann = ImageAnnotation(
            tool: .text,
            color: NSColor(selectedColor),
            lineWidth: strokeWidth,
            points: [pt],
            text: annotationText
        )
        annotations.append(ann)
        pendingTextPoint = nil
        annotationText = ""
    }

    // MARK: - SwiftUI Canvas Preview Drawing

    private func drawAnnotation(_ ann: ImageAnnotation, in context: inout GraphicsContext, size: CGSize) {
        guard let first = ann.points.first else { return }
        let color = Color(nsColor: ann.color)
        let scale = max(size.width / 800.0, 0.5)
        let lw = ann.lineWidth * scale

        switch ann.tool {
        case .pen, .highlighter:
            var path = Path()
            path.move(to: CGPoint(x: first.x * size.width, y: first.y * size.height))
            for pt in ann.points.dropFirst() {
                path.addLine(to: CGPoint(x: pt.x * size.width, y: pt.y * size.height))
            }
            let alpha = ann.tool == .highlighter ? 0.35 : 1.0
            let width = ann.tool == .highlighter ? lw * 3.2 : lw
            context.stroke(path, with: .color(color.opacity(alpha)), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))

        case .rect:
            guard let last = ann.points.last else { return }
            let rect = normalizedRect(first, last, size: size)
            context.stroke(Path(rect), with: .color(color), lineWidth: lw)

        case .ellipse:
            guard let last = ann.points.last else { return }
            let rect = normalizedRect(first, last, size: size)
            context.stroke(Path(ellipseIn: rect), with: .color(color), lineWidth: lw)

        case .blur:
            guard let last = ann.points.last else { return }
            let rect = normalizedRect(first, last, size: size)
            context.fill(Path(rect), with: .color(Color.gray.opacity(0.65)))
            context.stroke(Path(rect), with: .color(.white.opacity(0.6)), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))

        case .arrow:
            guard let last = ann.points.last else { return }
            let p1 = CGPoint(x: first.x * size.width, y: first.y * size.height)
            let p2 = CGPoint(x: last.x * size.width, y: last.y * size.height)
            let path = arrowPath(from: p1, to: p2, headLength: max(14, lw * 3.5))
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round))

        case .text:
            if let text = ann.text {
                let pt = CGPoint(x: first.x * size.width, y: first.y * size.height)
                let resolved = context.resolve(Text(text).font(.system(size: max(14, lw * 4.5), weight: .bold)).foregroundColor(color))
                context.draw(resolved, at: pt, anchor: .topLeading)
            }

        case .crop:
            break
        }
    }

    private func normalizedRect(_ a: CGPoint, _ b: CGPoint, size: CGSize) -> CGRect {
        CGRect(
            x: min(a.x, b.x) * size.width,
            y: min(a.y, b.y) * size.height,
            width: abs(b.x - a.x) * size.width,
            height: abs(b.y - a.y) * size.height
        )
    }

    private func arrowPath(from start: CGPoint, to end: CGPoint, headLength: CGFloat) -> Path {
        var path = Path()
        path.move(to: start)
        path.addLine(to: end)

        let angle = atan2(end.y - start.y, end.x - start.x)
        let arrowAngle: CGFloat = .pi / 6
        let p1 = CGPoint(
            x: end.x - headLength * cos(angle - arrowAngle),
            y: end.y - headLength * sin(angle - arrowAngle)
        )
        let p2 = CGPoint(
            x: end.x - headLength * cos(angle + arrowAngle),
            y: end.y - headLength * sin(angle + arrowAngle)
        )
        path.move(to: end)
        path.addLine(to: p1)
        path.move(to: end)
        path.addLine(to: p2)
        return path
    }

    // MARK: - High-Resolution Export & Crop

    private func applyCrop(_ normRect: CGRect) {
        let baseRendered = renderFinalImage()
        let imgSize = baseRendered.size
        guard let cg = baseRendered.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }

        let pixelW = CGFloat(cg.width)
        let pixelH = CGFloat(cg.height)
        let cropPixels = CGRect(
            x: normRect.origin.x * pixelW,
            y: normRect.origin.y * pixelH,
            width: normRect.width * pixelW,
            height: normRect.height * pixelH
        ).integral

        guard let croppedCG = cg.cropping(to: cropPixels) else { return }
        let newSize = NSSize(
            width: normRect.width * imgSize.width,
            height: normRect.height * imgSize.height
        )
        workingImage = NSImage(cgImage: croppedCG, size: newSize)
        annotations.removeAll()
        cropRectNormalized = nil
    }

    private func renderFinalImage() -> NSImage {
        let size = workingImage.size
        guard size.width > 0, size.height > 0 else { return workingImage }

        let result = NSImage(size: size)
        result.lockFocus()

        workingImage.draw(in: NSRect(origin: .zero, size: size))

        guard let cgContext = NSGraphicsContext.current?.cgContext else {
            result.unlockFocus()
            return workingImage
        }

        // Flip coordinates so top-left is (0,0), matching SwiftUI Canvas
        cgContext.saveGState()
        cgContext.translateBy(x: 0, y: size.height)
        cgContext.scaleBy(x: 1, y: -1)

        let scale = max(size.width / 800.0, 0.5)

        for ann in annotations {
            guard let first = ann.points.first else { continue }
            let lw = ann.lineWidth * scale
            cgContext.setStrokeColor(ann.color.cgColor)
            cgContext.setFillColor(ann.color.cgColor)
            cgContext.setLineWidth(lw)
            cgContext.setLineCap(.round)
            cgContext.setLineJoin(.round)

            switch ann.tool {
            case .pen, .highlighter:
                cgContext.saveGState()
                if ann.tool == .highlighter {
                    cgContext.setAlpha(0.35)
                    cgContext.setLineWidth(lw * 3.2)
                }
                cgContext.beginPath()
                cgContext.move(to: CGPoint(x: first.x * size.width, y: first.y * size.height))
                for pt in ann.points.dropFirst() {
                    cgContext.addLine(to: CGPoint(x: pt.x * size.width, y: pt.y * size.height))
                }
                cgContext.strokePath()
                cgContext.restoreGState()

            case .rect:
                guard let last = ann.points.last else { continue }
                let rect = normalizedRect(first, last, size: size)
                cgContext.stroke(rect)

            case .ellipse:
                guard let last = ann.points.last else { continue }
                let rect = normalizedRect(first, last, size: size)
                cgContext.strokeEllipse(in: rect)

            case .arrow:
                guard let last = ann.points.last else { continue }
                let p1 = CGPoint(x: first.x * size.width, y: first.y * size.height)
                let p2 = CGPoint(x: last.x * size.width, y: last.y * size.height)
                let headLen = max(14, lw * 3.5)
                let angle = atan2(p2.y - p1.y, p2.x - p1.x)
                let arrowAngle: CGFloat = .pi / 6

                cgContext.beginPath()
                cgContext.move(to: p1)
                cgContext.addLine(to: p2)
                cgContext.move(to: p2)
                cgContext.addLine(to: CGPoint(x: p2.x - headLen * cos(angle - arrowAngle), y: p2.y - headLen * sin(angle - arrowAngle)))
                cgContext.move(to: p2)
                cgContext.addLine(to: CGPoint(x: p2.x - headLen * cos(angle + arrowAngle), y: p2.y - headLen * sin(angle + arrowAngle)))
                cgContext.strokePath()

            case .blur:
                guard let last = ann.points.last else { continue }
                let rect = normalizedRect(first, last, size: size)
                drawPixellatedRegion(rect: rect, in: cgContext, canvasSize: size)

            case .text:
                if let text = ann.text {
                    let pt = CGPoint(x: first.x * size.width, y: first.y * size.height)
                    let attrs: [NSAttributedString.Key: Any] = [
                        .font: NSFont.boldSystemFont(ofSize: max(14, lw * 4.5)),
                        .foregroundColor: ann.color
                    ]
                    (text as NSString).draw(at: pt, withAttributes: attrs)
                }

            case .crop:
                break
            }
        }

        cgContext.restoreGState()
        result.unlockFocus()
        return result
    }

    private func drawPixellatedRegion(rect: CGRect, in cgContext: CGContext, canvasSize: CGSize) {
        guard let cg = workingImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
        let ciImage = CIImage(cgImage: cg)
        guard let filter = CIFilter(name: "CIPixellate") else { return }
        filter.setValue(ciImage, forKey: kCIInputImageKey)
        filter.setValue(max(12.0, min(canvasSize.width, canvasSize.height) / 35.0), forKey: kCIInputScaleKey)

        let ciContext = CIContext()
        guard let output = filter.outputImage,
              let pixCG = ciContext.createCGImage(output, from: ciImage.extent) else { return }

        cgContext.saveGState()
        cgContext.clip(to: rect)
        // Unflip locally to draw CGImage upright
        cgContext.translateBy(x: 0, y: canvasSize.height)
        cgContext.scaleBy(x: 1, y: -1)
        cgContext.draw(pixCG, in: CGRect(origin: .zero, size: canvasSize))
        cgContext.restoreGState()
    }

    private func exportPNG() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "Memora-\(Int(Date().timeIntervalSince1970)).png"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            let rendered = renderFinalImage()
            if let tiff = rendered.tiffRepresentation,
               let rep = NSBitmapImageRep(data: tiff),
               let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: url, options: .atomic)
            }
        }
    }

    private func aspectFitRect(imageSize: CGSize, containerSize: CGSize) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0,
              containerSize.width > 0, containerSize.height > 0 else {
            return CGRect(origin: .zero, size: CGSize(width: 400, height: 300))
        }
        let scale = min(containerSize.width / imageSize.width, containerSize.height / imageSize.height)
        let w = imageSize.width * scale
        let h = imageSize.height * scale
        return CGRect(x: 0, y: 0, width: w, height: h)
    }

    private func showStatus(_ message: String) {
        statusMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            if statusMessage == message {
                statusMessage = nil
            }
        }
    }
}

private extension CGSize {
    func insetBy(dx: CGFloat, dy: CGFloat) -> CGSize {
        CGSize(width: max(100, width - dx), height: max(100, height - dy))
    }
}
