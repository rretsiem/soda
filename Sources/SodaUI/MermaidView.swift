import AppKit
import SodaCore
import SwiftUI
import WebKit

/// On-demand Mermaid diagram renderer using macOS's built-in WebKit and bundled offline mermaid.min.js.
/// Only instantiated for `mermaid` fenced code blocks so plain Markdown stays 100% pure SwiftUI.
struct MermaidBlockView: View {
    let source: String

    @Environment(\.reader) private var reader
    @State private var renderedHeight: CGFloat = 180
    @State private var renderError: String?
    @State private var showSource = false
    @State private var isHovering = false

    private var palette: ThemePalette { reader.palette }
    private var fontScale: Double { reader.fontScale }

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
                    MermaidWebView(
                        source: source,
                        theme: reader.theme,
                        scheme: reader.scheme,
                        palette: palette,
                        renderedHeight: $renderedHeight,
                        renderError: $renderError
                    )
                    .frame(height: max(80, renderedHeight))
                    .padding(12)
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

                if isHovering || showSource {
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

                HoverCopyButton(isVisible: isHovering || showSource, helpText: "Copy Mermaid source") {
                    source
                }
            }
            .padding(8)
        }
        .onHover { isHovering = $0 }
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
    }
}

private struct MermaidWebView: NSViewRepresentable {
    let source: String
    let theme: SodaTheme
    let scheme: SchemeKind
    let palette: ThemePalette
    @Binding var renderedHeight: CGFloat
    @Binding var renderError: String?

    func makeCoordinator() -> Coordinator {
        Coordinator(renderedHeight: $renderedHeight, renderError: $renderError)
    }

    func makeNSView(context: Context) -> WKWebView {
        let contentController = WKUserContentController()
        contentController.add(context.coordinator, name: "mermaid")

        let config = WKWebViewConfiguration()
        config.userContentController = contentController

        let webView = TransparentScrollPassWebView(frame: .zero, configuration: config)
        webView.setValue(false, forKey: "drawsBackground")
        webView.navigationDelegate = context.coordinator

        context.coordinator.loadDiagram(in: webView, source: source, theme: theme, scheme: scheme, palette: palette)
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        context.coordinator.loadDiagramIfChanged(in: webView, source: source, theme: theme, scheme: scheme, palette: palette)
    }

    static func dismantleNSView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "mermaid")
    }

    @MainActor
    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        @Binding var renderedHeight: CGFloat
        @Binding var renderError: String?
        private var lastKey: String?

        init(renderedHeight: Binding<CGFloat>, renderError: Binding<String?>) {
            _renderedHeight = renderedHeight
            _renderError = renderError
        }

        func loadDiagramIfChanged(in webView: WKWebView, source: String, theme: SodaTheme, scheme: SchemeKind, palette: ThemePalette) {
            let key = reloadKey(theme: theme, scheme: scheme, source: source)
            guard key != lastKey else { return }
            loadDiagram(in: webView, source: source, theme: theme, scheme: scheme, palette: palette)
        }

        func loadDiagram(in webView: WKWebView, source: String, theme: SodaTheme, scheme: SchemeKind, palette: ThemePalette) {
            lastKey = reloadKey(theme: theme, scheme: scheme, source: source)
            guard let scriptURL = locateMermaidScript() else {
                renderError = "Bundled mermaid.min.js not found in app resources."
                return
            }

            let escapedSource = encodeJSONForScript(source, fallback: "\"\"")
            let escapedThemeVariables = encodeJSONForScript(
                MermaidTheme.variables(palette: palette, scheme: scheme),
                fallback: "{}"
            )

            let html = """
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
            <script src="\(scriptURL.lastPathComponent)"></script>
            </head>
            <body>
            <div id="container"></div>
            <script>
              (async () => {
                try {
                  const themeVariables = \(escapedThemeVariables);
                  // Mermaid's base theme checks darkMode truthiness; coerce the JSON string to boolean.
                  themeVariables.darkMode = themeVariables.darkMode === "true";
                  mermaid.initialize({
                    startOnLoad: false,
                    theme: "base",
                    themeVariables,
                    securityLevel: "strict",
                    fontFamily: "-apple-system, BlinkMacSystemFont, sans-serif"
                  });
                  const definition = \(escapedSource);
                  const { svg } = await mermaid.render("soda-mermaid-svg", definition);
                  const container = document.getElementById("container");
                  container.innerHTML = svg;
                  requestAnimationFrame(() => {
                    const rect = container.getBoundingClientRect();
                    window.webkit.messageHandlers.mermaid.postMessage({ height: Math.ceil(rect.height) });
                  });
                } catch (err) {
                  window.webkit.messageHandlers.mermaid.postMessage({ error: String(err && err.message ? err.message : err) });
                }
              })();
            </script>
            </body>
            </html>
            """

            webView.loadHTMLString(html, baseURL: scriptURL.deletingLastPathComponent())
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard let body = message.body as? [String: Any] else { return }
            let height = body["height"] as? CGFloat ?? (body["height"] as? Double).map { CGFloat($0) }
            let error = body["error"] as? String
            if let error {
                renderError = error
            } else if let height {
                renderError = nil
                renderedHeight = height
            }
        }

        private func reloadKey(theme: SodaTheme, scheme: SchemeKind, source: String) -> String {
            "\(theme.rawValue):\(scheme.rawValue):\(source)"
        }

        private func encodeJSONForScript<T: Encodable>(_ value: T, fallback: String) -> String {
            (try? JSONEncoder().encode(value))
                .flatMap { String(data: $0, encoding: .utf8) }
                .map {
                    $0.replacingOccurrences(of: "</", with: "<\\/")
                        .replacingOccurrences(of: "<!--", with: "<\\!--")
                } ?? fallback
        }

        private func locateMermaidScript() -> URL? {
            // Check Bundle.main paths first without touching Bundle.module (which fatalErrors if missing in a custom .app).
            if let nested = Bundle.main.resourceURL?.appendingPathComponent("Soda_SodaUI.bundle/Contents/Resources/mermaid.min.js"),
               FileManager.default.fileExists(atPath: nested.path) {
                return nested
            }
            if let direct = Bundle.main.resourceURL?.appendingPathComponent("mermaid.min.js"),
               FileManager.default.fileExists(atPath: direct.path) {
                return direct
            }
            if let moduleURL = Bundle.module.resourceURL?.appendingPathComponent("mermaid.min.js"),
               FileManager.default.fileExists(atPath: moduleURL.path) {
                return moduleURL
            }
            return nil
        }
    }
}

/// Forwards vertical scroll-wheel events to the enclosing SwiftUI ScrollView so scrolling never traps inside a diagram.
private final class TransparentScrollPassWebView: WKWebView {
    override func scrollWheel(with event: NSEvent) {
        if abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX) {
            nextResponder?.scrollWheel(with: event)
        } else {
            super.scrollWheel(with: event)
        }
    }
}
