import Quartz
import UniformTypeIdentifiers

// Subclass QLPreviewProvider + conform to QLPreviewingController.
// QLPreviewProvider handles NSExtensionRequestHandling plumbing;
// providePreview(for:completionHandler:) is the data-based method on QLPreviewingController.
// QLIsDataBasedPreview = true in Info.plist tells the system to call this path.
class PreviewViewController: QLPreviewProvider, QLPreviewingController {

    // MARK: - QLPreviewingController (data-based path)

    func providePreview(for request: QLFilePreviewRequest,
                        completionHandler handler: @escaping (QLPreviewReply?, Error?) -> Void) {
        let url = request.fileURL

        // Detect encoding: UTF-8 first, then latin-1
        let raw: String
        if let s = try? String(contentsOf: url, encoding: .utf8) {
            raw = s
        } else {
            raw = (try? String(contentsOf: url, encoding: .isoLatin1)) ?? ""
        }

        // JSON-encode for safe JS embedding (handles all escaping automatically)
        guard
            let jsonData = try? JSONEncoder().encode(raw),
            let markdownJSON = String(data: jsonData, encoding: .utf8)
        else {
            handler(nil, CocoaError(.fileReadUnknown))
            return
        }

        let htmlData = Data(Self.buildPage(markdownJSON: markdownJSON).utf8)

        let reply = QLPreviewReply(
            dataOfContentType: .html,
            contentSize: CGSize(width: 800, height: 600),
            createDataUsing: { _ in htmlData }
        )
        handler(reply, nil)
    }

    // MARK: - HTML construction

    private static func buildPage(markdownJSON: String) -> String {
        return """
        <!DOCTYPE html>
        <html lang="en">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>
        \(Self.css)
        </style>
        </head>
        <body>
        <article id="content"></article>
        <script>
        \(Self.markdownJS)
        (function() {
            var src = \(markdownJSON);
            document.getElementById('content').innerHTML = renderMarkdown(src);
        })();
        </script>
        </body>
        </html>
        """
    }

    // MARK: - CSS

    private static let css = """
    *, *::before, *::after { box-sizing: border-box; }

    :root {
        --bg:         #ffffff;
        --fg:         #1f2328;
        --link:       #0969da;
        --border:     #d0d7de;
        --code-bg:    #f6f8fa;
        --bq-border:  #d0d7de;
        --bq-fg:      #656d76;
        --tbl-border: #d0d7de;
        --hr:         #d8dee4;
        --mark-bg:    #fff8c5;
    }

    @media (prefers-color-scheme: dark) {
        :root {
            --bg:         #0d1117;
            --fg:         #e6edf3;
            --link:       #4493f8;
            --border:     #30363d;
            --code-bg:    #161b22;
            --bq-border:  #3d444d;
            --bq-fg:      #9198a1;
            --tbl-border: #3d444d;
            --hr:         #21262d;
            --mark-bg:    #bb800026;
        }
    }

    html { -webkit-text-size-adjust: 100%; }

    body {
        font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Helvetica, Arial, sans-serif;
        font-size: 16px;
        line-height: 1.6;
        color: var(--fg);
        background: var(--bg);
        max-width: 900px;
        margin: 0 auto;
        padding: 40px 32px 60px;
        word-wrap: break-word;
    }

    /* Headings */
    h1, h2, h3, h4, h5, h6 {
        margin-top: 1.5rem;
        margin-bottom: 0.75rem;
        font-weight: 600;
        line-height: 1.25;
        color: var(--fg);
    }
    h1 { font-size: 2em;    padding-bottom: 0.3em; border-bottom: 1px solid var(--border); }
    h2 { font-size: 1.5em;  padding-bottom: 0.3em; border-bottom: 1px solid var(--border); }
    h3 { font-size: 1.25em; }
    h4 { font-size: 1em; }
    h5 { font-size: 0.875em; }
    h6 { font-size: 0.85em; color: var(--bq-fg); }

    /* Paragraphs & spacing */
    p { margin: 0 0 1rem; }

    /* Links */
    a { color: var(--link); text-decoration: none; }
    a:hover { text-decoration: underline; }

    /* Inline code */
    code {
        font-family: "SF Mono", "Fira Code", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
        font-size: 85%;
        background: var(--code-bg);
        border-radius: 6px;
        padding: 0.2em 0.4em;
        white-space: break-spaces;
    }

    /* Code blocks */
    pre {
        font-family: "SF Mono", "Fira Code", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
        font-size: 85%;
        background: var(--code-bg);
        border-radius: 6px;
        padding: 1em 1.2em;
        overflow-x: auto;
        line-height: 1.5;
        margin: 0 0 1rem;
        border: 1px solid var(--border);
    }
    pre code { background: none; padding: 0; border-radius: 0; font-size: 100%; white-space: pre; }

    /* Blockquotes */
    blockquote {
        margin: 0 0 1rem;
        padding: 0.5em 1em;
        color: var(--bq-fg);
        border-left: 0.25em solid var(--bq-border);
        background: transparent;
    }
    blockquote > :first-child { margin-top: 0; }
    blockquote > :last-child  { margin-bottom: 0; }

    /* Tables */
    table {
        border-collapse: collapse;
        border-spacing: 0;
        margin-bottom: 1rem;
        width: max-content;
        max-width: 100%;
        overflow: auto;
        display: block;
    }
    table th, table td {
        padding: 6px 13px;
        border: 1px solid var(--tbl-border);
    }
    table th { font-weight: 600; background: var(--code-bg); }
    table tr:nth-child(2n) { background: color-mix(in srgb, var(--code-bg) 60%, transparent); }

    /* Horizontal rule */
    hr {
        height: 0.25em;
        border: none;
        background: var(--hr);
        margin: 1.5rem 0;
    }

    /* Images */
    img { max-width: 100%; height: auto; border-radius: 4px; }

    /* Lists */
    ul, ol { padding-left: 2em; margin-bottom: 1rem; }
    li { margin: 0.25em 0; }
    li > p { margin-bottom: 0.5em; }

    /* Task lists */
    li:has(> input[type="checkbox"]) {
        list-style: none;
        margin-left: -1.5em;
    }
    li > input[type="checkbox"] {
        margin-right: 0.4em;
        vertical-align: middle;
    }

    /* Strikethrough */
    del { opacity: 0.7; }

    /* Math blocks */
    .math-block {
        overflow-x: auto;
        padding: 0.5em 0;
        margin-bottom: 1rem;
    }

    /* Tight first-child / last-child cleanup */
    article > :first-child { margin-top: 0; }
    article > :last-child  { margin-bottom: 0; }
    """

    // MARK: - JavaScript Markdown Parser

    private static let markdownJS = #"""
    (function(global) {
    'use strict';

    function htmlEsc(s) {
        return String(s)
            .replace(/&/g, '&amp;')
            .replace(/</g, '&lt;')
            .replace(/>/g, '&gt;')
            .replace(/"/g, '&quot;');
    }

    function inlineToHtml(text) {
        // Protect code spans
        var spans = [];
        text = text.replace(/(`+)([^`]|[^`][\s\S]*?[^`])\1(?!`)/g, function(_, ticks, code) {
            var i = spans.length;
            spans.push('<code>' + htmlEsc(code.trim()) + '</code>');
            return '\x02' + i + '\x03';
        });

        // Escape HTML (preserve existing safe entities)
        text = text.replace(/&(?![a-zA-Z#][a-zA-Z0-9]*;)/g, '&amp;');
        text = text.replace(/</g, '&lt;').replace(/>/g, '&gt;');

        // Images before links
        text = text.replace(/!\[([^\]]*?)\]\(([^\s)]+?)(?:\s+"([^"]*)")?\)/g,
            function(_, alt, src, title) {
                var t = title ? ' title="' + htmlEsc(title) + '"' : '';
                return '<img src="' + src + '" alt="' + htmlEsc(alt) + '"' + t + ' style="max-width:100%">';
            });

        // Links
        text = text.replace(/\[([^\]]+?)\]\(([^\s)]+?)(?:\s+"([^"]*)")?\)/g,
            function(_, label, href, title) {
                var t = title ? ' title="' + htmlEsc(title) + '"' : '';
                return '<a href="' + href + '"' + t + '>' + label + '</a>';
            });

        // Bold + italic
        text = text.replace(/\*\*\*(.+?)\*\*\*/g, '<strong><em>$1</em></strong>');
        text = text.replace(/___(.+?)___/g,         '<strong><em>$1</em></strong>');

        // Bold
        text = text.replace(/\*\*(.+?)\*\*/g, '<strong>$1</strong>');
        text = text.replace(/__(.+?)__/g,      '<strong>$1</strong>');

        // Italic (avoid false positives at word boundaries)
        text = text.replace(/\*([^\s*](?:.*?[^\s*])?)\*/g, '<em>$1</em>');
        text = text.replace(/_([^\s_](?:.*?[^\s_])?)_/g,   '<em>$1</em>');

        // Strikethrough
        text = text.replace(/~~(.+?)~~/g, '<del>$1</del>');

        // Inline math
        text = text.replace(/\$([^$\n]+?)\$/g, '\\($1\\)');

        // Hard line breaks
        text = text.replace(/  \n/g, '<br>\n');
        text = text.replace(/\\\n/g, '<br>\n');

        // Restore code spans
        text = text.replace(/\x02(\d+)\x03/g, function(_, i) { return spans[+i]; });

        return text;
    }

    function isTableSep(line) {
        return /^\|?\s*:?-+:?\s*(\|\s*:?-+:?\s*)+\|?\s*$/.test(line.trim());
    }

    function parseTable(rows) {
        function splitRow(line) {
            return line.trim().replace(/^\||\|$/g, '').split('|').map(function(c) { return c.trim(); });
        }
        var headers = splitRow(rows[0]);
        var aligns = splitRow(rows[1]).map(function(c) {
            if (/^:-+:$/.test(c)) return 'center';
            if (/-+:$/.test(c))   return 'right';
            if (/^:-+/.test(c))   return 'left';
            return '';
        });

        var out = '<table>\n<thead>\n<tr>';
        headers.forEach(function(h, i) {
            var a = aligns[i] ? ' style="text-align:' + aligns[i] + '"' : '';
            out += '<th' + a + '>' + inlineToHtml(h) + '</th>';
        });
        out += '</tr>\n</thead>\n<tbody>\n';

        for (var r = 2; r < rows.length; r++) {
            var cells = splitRow(rows[r]);
            out += '<tr>';
            for (var c = 0; c < headers.length; c++) {
                var a = aligns[c] ? ' style="text-align:' + aligns[c] + '"' : '';
                out += '<td' + a + '>' + inlineToHtml(cells[c] || '') + '</td>';
            }
            out += '</tr>\n';
        }
        return out + '</tbody>\n</table>';
    }

    function parseList(lines) {
        var isOrdered = /^\s*\d+[.)]\s/.test(lines[0]);
        var tag = isOrdered ? 'ol' : 'ul';
        var baseInd = lines[0].match(/^(\s*)/)[1].length;
        var out = '<' + tag + '>\n';
        var i = 0;

        while (i < lines.length) {
            var line = lines[i];
            if (line.trim() === '') { i++; continue; }

            var ind = line.match(/^(\s*)/)[1].length;
            var isItem = isOrdered ? /^\s*\d+[.)]\s/.test(line) : /^\s*[-*+]\s/.test(line);
            if (!isItem || ind !== baseInd) { i++; continue; }

            var content = line.replace(/^\s*(?:\d+[.)]|[-*+])\s+/, '');
            i++;

            // Task list check
            var tm = content.match(/^\[([ xX])\]\s+([\s\S]*)$/);
            if (tm) {
                var chk = tm[1].toLowerCase() === 'x' ? ' checked' : '';
                content = '<input type="checkbox"' + chk + ' disabled> ' + tm[2];
            }

            // Collect sub-lines (nested content)
            var subLines = [];
            while (i < lines.length) {
                var next = lines[i];
                if (next.trim() === '') { i++; continue; }
                var ni = next.match(/^(\s*)/)[1].length;
                var nIsItem = isOrdered ? /^\s*\d+[.)]\s/.test(next) : /^\s*[-*+]\s/.test(next);
                if (nIsItem && ni === baseInd) break;
                if (ni > baseInd) { subLines.push(next); i++; }
                else break;
            }

            out += '<li>' + inlineToHtml(content);
            if (subLines.length) {
                var firstSub = subLines[0].trim();
                if (/^[-*+]\s/.test(firstSub) || /^\d+[.)]\s/.test(firstSub)) {
                    out += '\n' + parseList(subLines);
                }
            }
            out += '</li>\n';
        }

        return out + '</' + tag + '>';
    }

    global.renderMarkdown = function render(src) {
        if (!src) return '';

        // Strip front matter (YAML or TOML)
        src = src.replace(/^---\r?\n[\s\S]*?\r?\n---\r?\n?/, '');
        src = src.replace(/^\+\+\+\r?\n[\s\S]*?\r?\n\+\+\+\r?\n?/, '');

        // Normalize line endings
        src = src.replace(/\r\n/g, '\n').replace(/\r/g, '\n');

        var lines = src.split('\n');
        var out = '';
        var i = 0;

        while (i < lines.length) {
            var line = lines[i];

            // Blank
            if (line.trim() === '') { i++; continue; }

            // ATX heading
            var hm = line.match(/^(#{1,6})\s+(.*?)(?:\s+#+)?\s*$/);
            if (hm) {
                var lvl = hm[1].length, htxt = hm[2].trim();
                var hid = htxt.toLowerCase().replace(/[^\w\s-]/g, '').replace(/\s+/g, '-');
                out += '<h' + lvl + ' id="' + hid + '">' + inlineToHtml(htxt) + '</h' + lvl + '>\n';
                i++; continue;
            }

            // Setext heading
            if (i + 1 < lines.length) {
                if (/^=+\s*$/.test(lines[i+1]) && line.trim()) {
                    out += '<h1>' + inlineToHtml(line.trim()) + '</h1>\n';
                    i += 2; continue;
                }
                if (/^-+\s*$/.test(lines[i+1]) && line.trim() &&
                    !/^\s*[-*+]\s/.test(line) && !/^(\s*[-*_]\s*){3,}$/.test(line)) {
                    out += '<h2>' + inlineToHtml(line.trim()) + '</h2>\n';
                    i += 2; continue;
                }
            }

            // Horizontal rule (--- *** ___)
            if (/^[ \t]*(\*[ \t]*){3,}$/.test(line) ||
                /^[ \t]*(-[ \t]*){3,}$/.test(line)  ||
                /^[ \t]*(_[ \t]*){3,}$/.test(line)) {
                out += '<hr>\n'; i++; continue;
            }

            // Fenced code block
            var fm = line.match(/^(`{3,}|~{3,})\s*(\S+)?/);
            if (fm) {
                var fence = fm[1], lang = fm[2] || '', code = []; i++;
                while (i < lines.length && !lines[i].startsWith(fence)) { code.push(lines[i]); i++; }
                i++;
                var lc = lang ? ' class="language-' + htmlEsc(lang) + '"' : '';
                out += '<pre><code' + lc + '>' + htmlEsc(code.join('\n')) + '</code></pre>\n';
                continue;
            }

            // Indented code block
            if (/^(    |\t)/.test(line)) {
                var code = [];
                while (i < lines.length) {
                    if (/^(    |\t)/.test(lines[i])) {
                        code.push(lines[i].replace(/^(    |\t)/, '')); i++;
                    } else if (lines[i].trim() === '' && i+1 < lines.length && /^(    |\t)/.test(lines[i+1])) {
                        code.push(''); i++;
                    } else break;
                }
                while (code.length && code[code.length-1].trim() === '') code.pop();
                out += '<pre><code>' + htmlEsc(code.join('\n')) + '</code></pre>\n';
                continue;
            }

            // Blockquote
            if (/^>\s?/.test(line)) {
                var bq = [];
                while (i < lines.length && (/^>\s?/.test(lines[i]) ||
                       (lines[i].trim() === '' && i+1 < lines.length && /^>\s?/.test(lines[i+1])))) {
                    bq.push(lines[i].replace(/^>\s?/, '')); i++;
                }
                out += '<blockquote>\n' + render(bq.join('\n')) + '</blockquote>\n';
                continue;
            }

            // List
            if (/^\s*[-*+]\s/.test(line) || /^\s*\d+[.)]\s/.test(line)) {
                var baseInd = line.match(/^(\s*)/)[1].length;
                var listLines = [];
                while (i < lines.length) {
                    var l = lines[i];
                    if (l.trim() === '') {
                        var peek = i+1 < lines.length ? lines[i+1] : '';
                        var peekInd = peek.match(/^(\s*)/)[1].length;
                        var peekItem = /^\s*[-*+]\s/.test(peek) || /^\s*\d+[.)]\s/.test(peek);
                        if (peekItem && peekInd >= baseInd) { listLines.push(l); i++; continue; }
                        if (peekInd > baseInd)              { listLines.push(l); i++; continue; }
                        break;
                    }
                    var lInd = l.match(/^(\s*)/)[1].length;
                    var lItem = /^\s*[-*+]\s/.test(l) || /^\s*\d+[.)]\s/.test(l);
                    if (lInd < baseInd) break;
                    listLines.push(l); i++;
                }
                out += parseList(listLines) + '\n';
                continue;
            }

            // GFM table
            if (line.includes('|') && i+1 < lines.length && isTableSep(lines[i+1])) {
                var trows = [line, lines[i+1]]; i += 2;
                while (i < lines.length && lines[i].trim() !== '' && lines[i].includes('|')) {
                    trows.push(lines[i]); i++;
                }
                out += parseTable(trows) + '\n';
                continue;
            }

            // Math block $$
            if (line.trim() === '$$') {
                var math = []; i++;
                while (i < lines.length && lines[i].trim() !== '$$') { math.push(lines[i]); i++; }
                i++;
                out += '<div class="math-block">\\[' + htmlEsc(math.join('\n')) + '\\]</div>\n';
                continue;
            }

            // Paragraph
            var para = [];
            while (i < lines.length) {
                var pl = lines[i];
                if (pl.trim() === '') break;
                if (/^#{1,6}\s/.test(pl))   break;
                if (/^(`{3,}|~{3,})/.test(pl)) break;
                if (/^>\s?/.test(pl))        break;
                if (/^\s*[-*+]\s/.test(pl) || /^\s*\d+[.)]\s/.test(pl)) break;
                if (/^[ \t]*(\*[ \t]*){3,}$/.test(pl) || /^[ \t]*(-[ \t]*){3,}$/.test(pl) || /^[ \t]*(_[ \t]*){3,}$/.test(pl)) break;
                if (pl.includes('|') && i+1 < lines.length && isTableSep(lines[i+1])) break;
                para.push(pl); i++;
            }
            if (para.length) out += '<p>' + inlineToHtml(para.join('\n')) + '</p>\n';
        }

        return out;
    };

    })(window);
    """#
}
