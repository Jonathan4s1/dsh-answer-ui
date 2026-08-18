# 源码改动对照（A/B/C/D）

> 行号是相对的；按「函数名 + 唯一代码片段」定位即可。所有代码遵循仓库现有
> React 18 + 自动 JSX 运行时 + 显式 `.ts/.tsx` 导入后缀的约定。

---

## A. HTML 白名单渲染（`src/markdown/render.tsx`）

### A1. 新增 import

```ts
import DOMPurify from 'dompurify';
import { domToReact } from './katex.ts';
```

> `katex.ts` 里现成有 `domToReact(node, key)`（原为 KaTeX 的 DOM→React 映射，
> 含文本节点/属性/`style` 对象转换）。它目前是模块私有，需在 `katex.ts` 给
> 函数签名前加 `export`：

```ts
// katex.ts —— 把私有函数导出，供 render.tsx 复用
export function domToReact(node: Node, key: string | number): ReactNode { ... }
```

### A2. 新增 HTML 消毒配置 + 渲染函数

放在 `renderNode` 之前：

```tsx
/** 白名单：只放行“文档排版”类标签，与飞书文档的富文本能力对齐。 */
const HTML_SANITIZE: DOMPurify.Config = {
  ALLOWED_TAGS: [
    'table', 'thead', 'tbody', 'tfoot', 'tr', 'th', 'td', 'caption',
    'colgroup', 'col', 'details', 'summary',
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
};

function renderHtml(value: string, key: number, context: MarkdownRenderContext): ReactNode {
  // 流式阶段保持现状：原样文本，避免半截 <table> 闪变
  if (context.streaming) return value;
  const clean = DOMPurify.sanitize(value, HTML_SANITIZE);
  if (clean === '') return null;
  const nodes = [...new DOMParser()
    .parseFromString(clean, 'text/html').body.childNodes]
    .map((node, index) => domToReact(node, `${key}-${index}`));
  return nodes.length === 1 ? nodes[0] : <Fragment key={key}>{nodes}</Fragment>;
}
```

### A3. 改 `renderNode` 的一行

```tsx
// 改前
case "html": return node.value;

// 改后
case "html": return renderHtml(node.value, key, context);
```

---

## B. mermaid 流程图（`src/markdown/render.tsx` + 新增文件）

### B1. 新增 `src/markdown/MermaidBlock.tsx`

见同目录 `MermaidBlock.tsx`（完整文件，直接复制）。

### B2. `renderCode` 增加分支

```tsx
// 改前（math 分支之后直接回落到 CodeBlock）
  if (!context.streaming && lang === "math") return <Fragment>{renderTexToReact(`${node.value}\n`, true)}</Fragment>;
  return <CodeBlock ... />;

// 改后（在 math 之前插入 mermaid 分支）
  if (!context.streaming && lang === "mermaid") return <MermaidBlock code={node.value} key={key} />;
  if (!context.streaming && lang === "math") return <Fragment>{renderTexToReact(`${node.value}\n`, true)}</Fragment>;
  return <CodeBlock ... />;
```

同时在 `render.tsx` 顶部 `import { MermaidBlock } from './MermaidBlock.tsx';`。

### 行为约定（与现有 `math`/shiki 完全一致）

- 流式（`context.streaming`）时 mermaid 仍走 `CodeBlock` 纯文本，settled 后才渲染图；
- 语法错误 / 动态导入失败 → 回退 `CodeBlock`，不白屏；
- `mermaid` 通过动态 `import()` 自动 code-split，不进主包。

---

## C. 表格 / 标题样式（`src/markdown/MarkdownText.module.css`）

把以下规则追加到 CSS 模块末尾（源码用非哈希类名）：

```css
/* 飞书风表格：外框 + 表头底色 + 斑马纹 + 整宽对齐 */
.tableScroll {
  border: 1px solid var(--dsw-alias-border-l2);
  border-radius: 8px;
}
.tableScroll table {
  width: 100%;
  max-width: none;
  border-collapse: collapse;
}
.tableScroll thead th {
  background: var(--dsw-alias-interactive-bg-hover);
  border-bottom: 2px solid var(--dsw-alias-border-l3);
  white-space: nowrap;
}
.tableScroll tbody tr:nth-child(even) td {
  background: color-mix(in srgb, var(--dsw-alias-interactive-bg-hover) 55%, transparent);
}
.tableScroll tbody tr:hover td {
  background: var(--dsw-alias-interactive-bg-hover);
}
.tableScroll th,
.tableScroll td {
  vertical-align: top;
}
.tableScroll th:first-child,
.tableScroll td:first-child {
  padding-left: 16px;
}
.tableScroll th:last-child,
.tableScroll td:last-child {
  padding-right: 16px;
}

/* 标题分隔线（可选，营造文档章节感） */
.markdown h1 {
  padding-bottom: 10px;
  border-bottom: 1px solid var(--dsw-alias-border-l2);
}
.markdown h2 {
  padding-bottom: 8px;
  border-bottom: 1px solid var(--dsw-alias-border-l2);
}

/* 引用块：浅色底 + 圆角，区分度更高 */
.markdown blockquote {
  margin: 16px 0;
  padding: 10px 14px 10px 16px;
  border-left: 3px solid var(--dsw-alias-border-l3);
  background: var(--dsw-alias-interactive-bg-hover);
  border-radius: 0 8px 8px 0;
}
```

> 主题 token（`--dsw-alias-border-l2`、`--dsw-alias-interactive-bg-hover` 等）
> 在 `dsh-client-ui-theme` 里已定义明暗两套，自动适配浅色/深色。

---

## D. 依赖（`package.json`）

```diff
  "dependencies": {
+   "dompurify": "^3.2.0",
+   "mermaid": "^11.4.0",
    ...
  },
  "devDependencies": {
+   "@types/dompurify": "^3.0.5",
    ...
  }
```

---

## 测试回归

1. `render.tsx` 头部注明渲染 DOM 被 `tests/fixtures/markdown-dom` 逐字节钉死，
   改 A 后需重新生成含原始 HTML 用例的 fixture 并 diff 确认差异是「HTML 变元素」。
2. 新增用例：`<table>`/`<details>`/`<kbd>` 正常渲染；`<script>`/`<iframe>`/`onerror=`
   被剥离或保持文本；` ```mermaid ` 合法出 SVG、非法回退、流式仍是纯代码块。
3. `plain-text.ts`（摘要/标题投影）保持「原始 HTML 字面」不变，回归不连带破坏。
