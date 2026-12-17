#if canImport(AppKit)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif
import SodaCore
import SwiftUI
import WebKit

/// Renders a `mermaid` fenced code block via the shared offscreen `MermaidRenderer` and displays
/// the resulting Retina snapshot from cache so documents with many diagrams share one WebContent process.
struct MermaidBlockView: View {
    let source: String

    @Environment(\.reader) private var reader
    @Environment(\.displayScale) private var displayScale
    @State private var bucketWidth: CGFloat = 0
    @State private var renderedImage: PlatformImage?
    @State private var renderError: String?
    @State private var showSource = false
    @State private var isHovering = false

    private var palette: ThemePalette { reader.palette }
    private var fontScale: Double { reader.fontScale }

    private struct RenderKey: Equatable {
        let source: String
        let theme: SodaTheme
        let scheme: SchemeKind
        let palette: ThemePalette
        let width: Int
        let scale: Int
    }

    private var accessibilityLabel: String {
        let firstLine = source
            .split(whereSeparator: \.isNewline)
            .first?
            .trimmingCharacters(in: .whitespaces) ?? ""
        return firstLine.isEmpty ? "Diagram" : "Diagram: \(firstLine)"
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(alignment: .leading, spacing: 0) {
                if let error = renderError {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Mermaid diagram error", systemImage: "exclamationmark.triangle.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(reader.syntaxPalette.warning.color)
                        Text(error)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(palette.secondaryText.color)
                            .textSelection(.enabled)
                        ScrollView(.horizontal) {
                            Text(source)
                                .font(.system(size: 12.5 * fontScale, design: .monospaced))
                                .foregroundStyle(palette.text.color)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else if showSource {
                    ScrollView(.horizontal) {
                        Text(source)
                            .font(.system(size: 13 * fontScale, design: .monospaced))
                            .lineSpacing(4 * fontScale)
                            .foregroundStyle(palette.text.color)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                    }
                } else {
                    Group {
                        if let image = renderedImage {
                            Image(platformImage: image)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(maxWidth: image.size.width)
                                .frame(maxWidth: .infinity)
                        } else {
                            ProgressView()
                                .controlSize(.small)
                                .frame(maxWidth: .infinity)
                                .frame(height: 120)
                        }
                    }
                    .padding(12)
                    .task(id: RenderKey(
                        source: source,
                        theme: reader.theme,
                        scheme: reader.scheme,
                        palette: palette,
                        width: Int(bucketWidth),
                        scale: Int(displayScale * 10)
                    )) {
                        guard bucketWidth > 0 else { return }
                        if let cached = MermaidRenderer.shared.cachedImage(
                            source: source,
                            theme: reader.theme,
                            scheme: reader.scheme,
                            palette: palette,
                            width: bucketWidth,
                            scale: displayScale
                        ) {
                            renderedImage = cached
                            renderError = nil
                            return
                        }
                        do {
                            let image = try await MermaidRenderer.shared.render(
                                source: source,
                                theme: reader.theme,
                                scheme: reader.scheme,
                                palette: palette,
                                width: bucketWidth,
                                scale: displayScale
                            )
                            guard !Task.isCancelled else { return }
                            renderedImage = image
                            renderError = nil
                        } catch is CancellationError {
                            return
                        } catch {
                            guard !Task.isCancelled else { return }
                            renderedImage = nil
                            renderError = error.localizedDescription
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { _, newWidth in
                guard newWidth > 0 else { return }
                let bucket = max(160, ((newWidth - 24) / 40).rounded(.down) * 40)
                if bucket != bucketWidth {
                    bucketWidth = bucket
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(palette.codeBackground.color)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(palette.border.color, lineWidth: 1)
                    )
            )

            HStack(spacing: 6) {
                Text("mermaid")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(palette.secondaryText.color)

                let showControls = isHovering || showSource || !platformSupportsHover
                if showControls {
                    Button {
                        showSource.toggle()
                    } label: {
                        Image(systemName: showSource ? "eye" : "chevron.left.forwardslash.chevron.right")
                            .font(.system(size: 11))
                            .foregroundStyle(palette.secondaryText.color)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 5))
                    }
                    .buttonStyle(.plain)
                    .help(showSource ? "Show diagram" : "View Mermaid source")
                }

                HoverCopyButton(isVisible: showControls, helpText: "Copy Mermaid source") {
                    source
                }
            }
            .padding(8)
        }
        #if os(macOS)
        .onHover { isHovering = $0 }
        #endif
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityLabel)
        .onChange(of: source) { _, _ in
            renderError = nil
        }
        .onChange(of: reader.scheme) { _, _ in
            renderError = nil
        }
        .onChange(of: reader.theme) { _, _ in
            renderError = nil
        }
        .onChange(of: reader.palette) { _, _ in
            renderError = nil
        }
    }
}

private enum MermaidRenderError: LocalizedError {
    case missingScript
    case timedOut
    case processTerminated
    case script(String)

    var errorDescription: String? {
        switch self {
        case .missingScript:
            "Bundled mermaid.min.js not found in app resources."
        case .timedOut:
            "Mermaid diagram rendering timed out."
        case .processTerminated:
            "Mermaid renderer restarted unexpectedly."
        case .script(let message):
            message
        }
    }
}

/// Shared offscreen `WKWebView` worker that loads `mermaid.min.js` once, serializes diagram
/// renders across documents, and caches Retina snapshots with a byte-cost cap.
@MainActor
final class MermaidRenderer: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
    static let shared = MermaidRenderer()

    private struct Waiter {
        let id: UInt64
        let continuation: CheckedContinuation<PlatformImage, Error>
    }

    private struct Request {
        let id: UInt64
        let source: String
        let theme: SodaTheme
        let scheme: SchemeKind
        let palette: ThemePalette
        let width: CGFloat
        let scale: CGFloat
        let key: NSString
        let scriptURL: URL
        var waiters: [Waiter]
    }

    private let cache: NSCache<NSString, PlatformImage> = {
        let cache = NSCache<NSString, PlatformImage>()
        cache.countLimit = 48
        cache.totalCostLimit = 64 * 1024 * 1024
        return cache
    }()

    // Hosting the offscreen WKWebView in an unshown window gives WebKit a Retina backing scale factor.
    #if canImport(AppKit)
    private var hostWindow: NSWindow?
    #elseif canImport(UIKit)
    private var hostWindow: UIWindow?
    #endif
    private var webView: WKWebView?
    private var isShellLoaded = false
    private var isShellLoading = false
    private var didLocateScript = false
    private var cachedScriptURL: URL?
    private var nextRequestID: UInt64 = 0
    private var queue: [Request] = []
    private var active: Request?
    private var timeoutTask: Task<Void, Never>?

    private override init() {
        super.init()
    }

    func cachedImage(
        source: String,
        theme: SodaTheme,
        scheme: SchemeKind,
        palette: ThemePalette,
        width: CGFloat,
        scale: CGFloat
    ) -> PlatformImage? {
        cache.object(forKey: cacheKey(theme: theme, scheme: scheme, palette: palette, width: width, scale: scale, source: source))
    }

    func render(
        source: String,
        theme: SodaTheme,
        scheme: SchemeKind,
        palette: ThemePalette,
        width: CGFloat,
        scale: CGFloat
    ) async throws -> PlatformImage {
        let key = cacheKey(theme: theme, scheme: scheme, palette: palette, width: width, scale: scale, source: source)
        if let cached = cache.object(forKey: key) {
            return cached
        }
        guard let scriptURL = locateMermaidScript() else {
            throw MermaidRenderError.missingScript
        }

        nextRequestID &+= 1
        let waiterID = nextRequestID

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                if Task.isCancelled {
                    continuation.resume(throwing: CancellationError())
                    return
                }
                let waiter = Waiter(id: waiterID, continuation: continuation)
                // Coalesce duplicate in-flight requests so identical slow/failing diagrams share one render.
                if active?.key == key {
                    active?.waiters.append(waiter)
                    return
                }
                if let index = queue.firstIndex(where: { $0.key == key }) {
                    queue[index].waiters.append(waiter)
                    return
                }
                let request = Request(
                    id: waiterID,
                    source: source,
                    theme: theme,
                    scheme: scheme,
                    palette: palette,
                    width: width,
                    scale: scale,
                    key: key,
                    scriptURL: scriptURL,
                    waiters: [waiter]
                )
                queue.append(request)
                drainQueueIfIdle()
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                self?.cancel(waiterID: waiterID)
            }
        }
    }

    private func cancel(waiterID: UInt64) {
        if let qIndex = queue.firstIndex(where: { $0.waiters.contains(where: { $0.id == waiterID }) }) {
            if let wIndex = queue[qIndex].waiters.firstIndex(where: { $0.id == waiterID }) {
                let removed = queue[qIndex].waiters.remove(at: wIndex)
                removed.continuation.resume(throwing: CancellationError())
            }
            if queue[qIndex].waiters.isEmpty {
                queue.remove(at: qIndex)
            }
            return
        }
        if var current = active,
           let wIndex = current.waiters.firstIndex(where: { $0.id == waiterID }) {
            let removed = current.waiters.remove(at: wIndex)
            active = current
            removed.continuation.resume(throwing: CancellationError())
            if current.waiters.isEmpty {
                if isShellLoading && queue.isEmpty {
                    webView?.stopLoading()
                    isShellLoading = false
                }
                finishActive(id: current.id, result: .failure(CancellationError()))
            }
        }
    }

    private func drainQueueIfIdle() {
        guard active == nil, !queue.isEmpty else { return }
        let request = queue.removeFirst()

        if let cached = cache.object(forKey: request.key) {
            for waiter in request.waiters {
                waiter.continuation.resume(returning: cached)
            }
            drainQueueIfIdle()
            return
        }

        active = request
        let view = ensureWebView(width: request.width, scale: request.scale)
        resize(view, to: CGSize(width: request.width, height: 100), scale: request.scale)

        timeoutTask?.cancel()
        timeoutTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: .seconds(10))
            } catch {
                return
            }
            guard let self, self.active?.id == request.id else { return }
            // Tear down a wedged WebContent process so subsequent diagrams start fresh.
            self.tearDownWebView()
            self.finishActive(id: request.id, result: .failure(MermaidRenderError.timedOut))
        }

        if isShellLoaded {
            dispatchRender(request, in: view)
        } else if !isShellLoading {
            isShellLoading = true
            let shell = buildShellHTML(scriptName: request.scriptURL.lastPathComponent)
            view.loadHTMLString(shell, baseURL: request.scriptURL.deletingLastPathComponent())
        }
    }

    private func dispatchRender(_ request: Request, in view: WKWebView) {
        let sourceJSON = encodeJSON(request.source, fallback: "\"\"")
        let themeJSON = encodeJSON(
            MermaidTheme.variables(palette: request.palette, scheme: request.scheme),
            fallback: "{}"
        )
        let js = "void window.__sodaRender(\(request.id), \(sourceJSON), \(themeJSON));"
        view.evaluateJavaScript(js) { [weak self] _, error in
            guard let error else { return }
            Task { @MainActor [weak self] in
                self?.finishActive(id: request.id, result: .failure(error))
            }
        }
    }

    private func finishActive(id: UInt64, result: Result<PlatformImage, Error>) {
        guard let current = active, current.id == id else { return }
        active = nil
        timeoutTask?.cancel()
        timeoutTask = nil
        switch result {
        case .success(let image):
            let cost = Int(image.size.width * current.scale * image.size.height * current.scale * 4)
            cache.setObject(image, forKey: current.key, cost: max(1, cost))
            for waiter in current.waiters {
                waiter.continuation.resume(returning: image)
            }
        case .failure(let error):
            for waiter in current.waiters {
                waiter.continuation.resume(throwing: error)
            }
        }
        drainQueueIfIdle()
    }

    private func ensureWebView(width: CGFloat, scale: CGFloat) -> WKWebView {
        if let webView {
            return webView
        }
        let contentController = WKUserContentController()
        contentController.add(self, name: "mermaid")

        let config = WKWebViewConfiguration()
        config.userContentController = contentController

        let initialRect = CGRect(origin: .zero, size: CGSize(width: width, height: 100))
        let view = WKWebView(frame: initialRect, configuration: config)
        view.navigationDelegate = self

        #if canImport(AppKit)
        view.underPageBackgroundColor = .clear
        let screen = NSScreen.screens.first(where: { abs($0.backingScaleFactor - scale) < 0.05 }) ?? NSScreen.main
        let window = NSWindow(
            contentRect: initialRect,
            styleMask: .borderless,
            backing: .buffered,
            defer: false,
            screen: screen
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.isReleasedWhenClosed = false
        window.contentView = view
        self.hostWindow = window
        #elseif canImport(UIKit)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.underPageBackgroundColor = .clear
        let window: UIWindow
        if let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })
            ?? UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
            window = UIWindow(windowScene: scene)
            window.frame = initialRect
        } else {
            window = UIWindow(frame: initialRect)
        }
        let host = UIViewController()
        host.view.backgroundColor = .clear
        host.view.addSubview(view)
        window.rootViewController = host
        window.isUserInteractionEnabled = false
        window.windowLevel = .normal - 1
        window.alpha = 0.01
        window.isHidden = false
        self.hostWindow = window
        #endif

        self.webView = view
        self.isShellLoaded = false
        self.isShellLoading = false
        return view
    }

    private func tearDownWebView() {
        webView?.navigationDelegate = nil
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "mermaid")
        webView?.stopLoading()
        #if canImport(AppKit)
        hostWindow?.contentView = nil
        hostWindow?.close()
        #elseif canImport(UIKit)
        webView?.removeFromSuperview()
        hostWindow?.isHidden = true
        hostWindow?.rootViewController = nil
        #endif
        webView = nil
        hostWindow = nil
        isShellLoaded = false
        isShellLoading = false
    }

    private func resize(_ view: WKWebView, to size: CGSize, scale: CGFloat) {
        #if canImport(AppKit)
        if let window = hostWindow,
           let screen = NSScreen.screens.first(where: { abs($0.backingScaleFactor - scale) < 0.05 }),
           window.screen != screen {
            window.setFrameOrigin(screen.frame.origin)
        }
        hostWindow?.setContentSize(size)
        view.setFrameSize(size)
        view.layoutSubtreeIfNeeded()
        #elseif canImport(UIKit)
        hostWindow?.frame = CGRect(origin: .zero, size: size)
        view.frame = CGRect(origin: .zero, size: size)
        view.setNeedsLayout()
        view.layoutIfNeeded()
        #endif
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        guard let body = message.body as? [String: Any],
              let idNumber = body["id"] as? NSNumber else { return }
        let requestID = idNumber.uint64Value
        guard let current = active, current.id == requestID else { return }

        if let error = body["error"] as? String {
            finishActive(id: requestID, result: .failure(MermaidRenderError.script(error)))
            return
        }

        let rawHeight = body["height"] as? CGFloat ?? (body["height"] as? Double).map { CGFloat($0) }
        guard let rawHeight, let view = webView else {
            finishActive(id: requestID, result: .failure(MermaidRenderError.script("Invalid diagram metrics returned.")))
            return
        }
        let size = CGSize(width: current.width, height: max(1, ceil(rawHeight)))
        resize(view, to: size, scale: current.scale)

        let config = WKSnapshotConfiguration()
        config.rect = CGRect(origin: .zero, size: size)
        config.snapshotWidth = NSNumber(value: Double(size.width))
        config.afterScreenUpdates = true

        Task { @MainActor [weak self] in
            do {
                let image = try await view.takeSnapshot(configuration: config)
                #if canImport(AppKit)
                image.size = size
                #endif
                self?.finishActive(id: requestID, result: .success(image))
            } catch {
                self?.finishActive(id: requestID, result: .failure(error))
            }
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard webView === self.webView else { return }
        isShellLoading = false
        isShellLoaded = true
        if let current = active {
            dispatchRender(current, in: webView)
        }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        guard webView === self.webView else { return }
        let currentID = active?.id
        tearDownWebView()
        if let currentID {
            finishActive(id: currentID, result: .failure(MermaidRenderError.processTerminated))
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        guard webView === self.webView else { return }
        isShellLoading = false
        isShellLoaded = false
        guard let current = active else { return }
        let nsError = error as NSError
        guard !(nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled) else { return }
        finishActive(id: current.id, result: .failure(error))
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        guard webView === self.webView else { return }
        isShellLoading = false
        isShellLoaded = false
        guard let current = active else { return }
        let nsError = error as NSError
        guard !(nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled) else { return }
        finishActive(id: current.id, result: .failure(error))
    }

    private func buildShellHTML(scriptName: String) -> String {
        """
        <!doctype html>
        <html>
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>
          html, body {
            margin: 0;
            padding: 0;
            background: transparent;
            overflow-x: auto;
            overflow-y: hidden;
            font-family: -apple-system, BlinkMacSystemFont, sans-serif;
          }
          #container {
            display: flex;
            justify-content: center;
            padding: 8px 4px;
          }
          #container svg {
            max-width: 100%;
            height: auto;
          }
        </style>
        <script src="\(scriptName)"></script>
        <script>
          window.__sodaRender = async function(requestId, definition, themeVariables) {
            const container = document.getElementById("container");
            container.innerHTML = "";
            try {
              // Mermaid's base theme checks darkMode truthiness; coerce the JSON string to boolean.
              themeVariables.darkMode = themeVariables.darkMode === "true";
              mermaid.initialize({
                startOnLoad: false,
                theme: "base",
                themeVariables,
                securityLevel: "strict",
                fontFamily: "-apple-system, BlinkMacSystemFont, sans-serif"
              });
              const { svg } = await mermaid.render("soda-mermaid-svg-" + requestId, definition);
              container.innerHTML = svg;
              // Use setTimeout instead of requestAnimationFrame because offscreen WebViews may throttle rAF.
              setTimeout(() => {
                const rect = container.getBoundingClientRect();
                window.webkit.messageHandlers.mermaid.postMessage({ id: requestId, height: Math.ceil(rect.height) });
              }, 0);
            } catch (err) {
              window.webkit.messageHandlers.mermaid.postMessage({ id: requestId, error: String(err && err.message ? err.message : err) });
            }
          };
        </script>
        </head>
        <body>
        <div id="container"></div>
        </body>
        </html>
        """
    }

    private func cacheKey(
        theme: SodaTheme,
        scheme: SchemeKind,
        palette: ThemePalette,
        width: CGFloat,
        scale: CGFloat,
        source: String
    ) -> NSString {
        let paletteSig = "\(palette.background.hex)-\(palette.text.hex)-\(palette.accent.hex)"
        return "\(theme.rawValue):\(scheme.rawValue):\(paletteSig):\(Int(width)):\(Int(scale * 10)):\(StableHash.fnv1a64Hex(source))" as NSString
    }

    private func encodeJSON<T: Encodable>(_ value: T, fallback: String) -> String {
        (try? JSONEncoder().encode(value))
            .flatMap { String(data: $0, encoding: .utf8) } ?? fallback
    }

    private func locateMermaidScript() -> URL? {
        if didLocateScript {
            return cachedScriptURL
        }
        didLocateScript = true
        // Check Bundle.main paths first without touching Bundle.module (which fatalErrors if missing in a custom .app).
        if let nested = Bundle.main.resourceURL?.appendingPathComponent("Soda_SodaUI.bundle/Contents/Resources/mermaid.min.js"),
           FileManager.default.fileExists(atPath: nested.path) {
            cachedScriptURL = nested
            return nested
        }
        if let direct = Bundle.main.resourceURL?.appendingPathComponent("mermaid.min.js"),
           FileManager.default.fileExists(atPath: direct.path) {
            cachedScriptURL = direct
            return direct
        }
        if let moduleURL = Bundle.module.resourceURL?.appendingPathComponent("mermaid.min.js"),
           FileManager.default.fileExists(atPath: moduleURL.path) {
            cachedScriptURL = moduleURL
            return moduleURL
        }
        return nil
    }
}
