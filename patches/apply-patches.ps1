$ErrorActionPreference = 'Stop'
$repo = 'D:\Documents\deepseek-harness\deepseek-harness-master'
$pk = Join-Path $repo 'packages\client\ui-primitives'

function ReplaceText([string]$path, [string]$old, [string]$new) {
  $c = [System.IO.File]::ReadAllText($path)
  if (-not $c.Contains($old)) {
    throw "NOT FOUND in $(Split-Path $path -Leaf): $($old.Substring(0, [Math]::Min(80, $old.Length)))"
  }
  $c = $c.Replace($old, $new)
  $enc = New-Object System.Text.UTF8Encoding($false)
  [System.IO.File]::WriteAllText($path, $c, $enc)
  Write-Output "OK  $(Split-Path $path -Leaf)"
}

# 1) katex.tsx: export domToReact
ReplaceText (Join-Path $pk 'src\markdown\katex.tsx') `
  'function domToReact(node: ChildNode, key: number): ReactNode {' `
  'export function domToReact(node: ChildNode, key: number): ReactNode {'

# 2) render.tsx: imports
ReplaceText (Join-Path $pk 'src\markdown\render.tsx') `
  "import { CodeBlock } from './CodeBlock.tsx'`nimport { renderTexToReact } from './katex.tsx'" `
  "import DOMPurify from 'dompurify'`nimport { CodeBlock } from './CodeBlock.tsx'`nimport { renderTexToReact, domToReact } from './katex.tsx'`nimport { MermaidBlock } from './MermaidBlock.tsx'"

# 3) render.tsx: insert renderHtml + sanitize config before renderNode
$renderHtml = @'
/**
 * Allowlist for raw HTML authored in assistant markdown. Only document-layout
 * tags are admitted; DOMPurify strips everything else (scripts, iframes,
 * event handlers, javascript: URLs) before the tree maps to React, so no
 * untrusted HTML enters the DOM. Streaming renders raw HTML as literal text,
 * matching the settled-only rule already used for fences and TeX.
 */
const HTML_SANITIZE: DOMPurify.Config = {
  ALLOWED_TAGS: [
    'table', 'thead', 'tbody', 'tfoot', 'tr', 'th', 'td', 'caption', 'colgroup', 'col',
    'details', 'summary',
    'h1', 'h2', 'h3', 'h4', 'h5', 'h6',
    'p', 'div', 'span', 'br', 'hr',
    'ul', 'ol', 'li', 'dl', 'dt', 'dd',
    'strong', 'em', 'b', 'i', 'u', 's', 'mark', 'sub', 'sup', 'abbr',
    'code', 'pre', 'blockquote', 'a', 'img', 'kbd', 'small',
  ],
  ALLOWED_ATTR: [
    'href', 'title', 'alt', 'src', 'colspan', 'rowspan', 'scope', 'align', 'open',
    'class', 'id', 'lang', 'dir', 'start',
  ],
  ALLOW_DATA_ATTR: false,
}

function renderHtml(value: string, key: Key, context: MarkdownRenderContext): ReactNode {
  if (context.streaming) return value
  const clean = DOMPurify.sanitize(value, HTML_SANITIZE)
  if (clean === '') return null
  const parsed = new DOMParser().parseFromString(clean, 'text/html')
  const nodes = [...parsed.body.childNodes].map(domToReact)
  return nodes.length === 1 ? nodes[0] : <Fragment key={key}>{nodes}</Fragment>
}

'@
ReplaceText (Join-Path $pk 'src\markdown\render.tsx') `
  'function renderNode(node: Md.RootContent, key: Key, context: MarkdownRenderContext): ReactNode {' `
  ($renderHtml + "function renderNode(node: Md.RootContent, key: Key, context: MarkdownRenderContext): ReactNode {")

# 4) render.tsx: case 'html'
ReplaceText (Join-Path $pk 'src\markdown\render.tsx') `
  "    case 'html':`n      // No HTML parser enters the pipeline: raw HTML stays literal text.`n      return node.value" `
  "    case 'html':`n      return renderHtml(node.value, key, context)"

# 5) render.tsx: mermaid branch in renderCode
ReplaceText (Join-Path $pk 'src\markdown\render.tsx') `
  "  if (!context.streaming && lang === 'math') {" `
  "  if (!context.streaming && lang === 'mermaid') {`n    return <MermaidBlock key={key} code={node.value} />`n  }`n  if (!context.streaming && lang === 'math') {"

# 6) package.json: add dompurify + mermaid
ReplaceText (Join-Path $pk 'package.json') `
  '    "katex": "^0.16.47",' `
  "    "katex": "^0.16.47",`n    "dompurify": "^3.2.0",`n    "mermaid": "^11.4.0","

# 7) write MermaidBlock.tsx
$mermaid = @'
import { useEffect, useId, useState } from 'react'
import { CodeBlock } from './CodeBlock.tsx'

/**
 * Settled-markdown mermaid diagram renderer. Only invoked when
 * `context.streaming === false` (renderCode keeps fences as plain CodeBlocks
 * while streaming, matching the existing math/shiki rule). Mermaid is large
 * (~1MB+), so it loads via dynamic import and code-splits out of the main
 * bundle; a load or render failure falls back to CodeBlock so nothing blanks.
 */

let mermaidPromise: Promise<typeof import('mermaid')> | undefined

function loadMermaid(): Promise<typeof import('mermaid')> {
  mermaidPromise ??= import('mermaid')
  return mermaidPromise
}

export function MermaidBlock({ code }: { code: string }) {
  const id = `mmd${useId().replace(/[^a-zA-Z0-9]/g, '')}`
  const [svg, setSvg] = useState<string | null>(null)
  const [error, setError] = useState<unknown>(null)

  useEffect(() => {
    let cancelled = false
    setError(null)
    setSvg(null)
    loadMermaid()
      .then(async ({ default: mermaid }) => {
        mermaid.initialize({ startOnLoad: false, securityLevel: 'strict' })
        const result = await mermaid.render(id, code)
        if (!cancelled) setSvg(result.svg)
      })
      .catch((e: unknown) => {
        if (!cancelled) setError(e)
      })
    return () => {
      cancelled = true
    }
  }, [code, id])

  if (error) {
    return <CodeBlock code={code} lang="mermaid" />
  }
  if (svg === null) {
    return <div style={{ padding: '12px 0', color: 'var(--dsw-alias-label-secondary)' }}>Rendering diagram...</div>
  }
  return <div style={{ margin: '16px 0', overflowX: 'auto' }} dangerouslySetInnerHTML={{ __html: svg }} />
}
'@
$mermaidPath = Join-Path $pk 'src\markdown\MermaidBlock.tsx'
$enc = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($mermaidPath, $mermaid, $enc)
Write-Output "OK  MermaidBlock.tsx (new)"

Write-Output "ALL PATCHES APPLIED"
