import { useEffect, useId, useState } from 'react';
import { CodeBlock } from './CodeBlock.tsx';

/**
 * Settled-markdown 的 mermaid 流程图渲染器。
 *
 * 与 `renderCode` 的既有约定一致：只在 `context.streaming === false` 时被调用，
 * 流式阶段仍由 `CodeBlock` 以纯文本呈现。mermaid 体积较大（约 1MB+），因此通过
 * 动态 import 按需加载并自动 code-split，不进主包；加载或渲染失败时回退到
 * `CodeBlock`，绝不白屏。
 */

let mermaidPromise: Promise<typeof import('mermaid')> | undefined;

function loadMermaid(): Promise<typeof import('mermaid')> {
  mermaidPromise ??= import('mermaid');
  return mermaidPromise;
}

export function MermaidBlock({ code }: { code: string }) {
  // 每次渲染必须唯一 id，避免多个图之间互相覆盖
  const id = `mmd${useId().replace(/[^a-zA-Z0-9]/g, '')}`;
  const [svg, setSvg] = useState<string | null>(null);
  const [error, setError] = useState<unknown>(null);

  useEffect(() => {
    let cancelled = false;
    setError(null);
    setSvg(null);
    loadMermaid()
      .then(async ({ default: mermaid }) => {
        mermaid.initialize({ startOnLoad: false, securityLevel: 'strict' });
        const result = await mermaid.render(id, code);
        if (!cancelled) setSvg(result.svg);
      })
      .catch((e: unknown) => {
        if (!cancelled) setError(e);
      });
    return () => {
      cancelled = true;
    };
  }, [code, id]);

  if (error) {
    // 语法错误：退回普通代码块，用户仍能看到源码
    return <CodeBlock code={code} lang="mermaid" />;
  }
  if (svg === null) {
    return (
      <div style={{ padding: '12px 0', color: 'var(--dsw-alias-label-secondary)' }}>
        渲染流程图中…
      </div>
    );
  }
  return (
    <div
      style={{ margin: '16px 0', overflowX: 'auto' }}
      dangerouslySetInnerHTML={{ __html: svg }}
    />
  );
}
