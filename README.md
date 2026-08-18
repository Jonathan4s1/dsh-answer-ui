# dsh-answer-ui

DeepSeek Harness 回答界面美化包：让回复渲染成「精致 PPT / 智能纪要可视化报告」风格。

## 包含的效果

1. **HTML 渲染** —— 回复里的 `<div>/<table>/<details>` 等按白名单消毒后真实渲染（含内联样式）
2. **mermaid 流程图** —— ` ```mermaid ` 代码块渲染成图
3. **墨绿 / 琥珀 / 青瓷 / 铜红主题** —— 全局换肤，深色模式完整适配
4. **组件库** —— 封面 / 大数字章节头 / 卡片 / 徽章 / 提示框 / 时间线 / 待办 / 金句 / 统计 / 步骤（`h-*` 与 `r-*` class）
5. **排版技能 `ppt-reply-design`** —— agent 自动按此规范输出（克制配色 + 层级 + 留白 + 签名）

## 目录结构

```
dsh-answer-ui/
├── SKILL.md               # 排版技能（安装到 ~/.dsh/skills/ppt-reply-design/）
├── css/answer-ui.css      # 全部主题 + 组件样式（合并单文件）
├── install.ps1            # 一键安装：技能 + CSS
├── README.md
└── patches/               # HTML 渲染与 mermaid 的源码补丁
    ├── changes.md         # 改动说明（改前/改后）
    ├── MermaidBlock.tsx   # 新增的流程图组件
    └── apply-patches.ps1  # 自动应用补丁（需 DSH 源码）
```

## 安装步骤

### A. 快速安装（DSH 已打过 HTML 渲染补丁的机器）

```powershell
pwsh -File install.ps1
```

装两样东西：技能（`~/.dsh/skills/ppt-reply-design/`，跨项目持久）+ CSS（追加到前端 `index-*.css`）。装完浏览器 Ctrl+F5 刷新。

### B. 完整安装（全新 DSH 机器）

HTML 渲染是**源码级改动**，全新机器要先打补丁再重建：

1. 获取 DSH 源码（https://github.com/deepseek-ai/deepseek-harness）
2. 按 `patches/changes.md` 修改源码，或运行 `patches/apply-patches.ps1`（先把 DSH 源码路径传入）
3. 重新构建前端：

```bash
pnpm install
pnpm exec tsdown --config-loader tsx --env.DSH_BUILD_FACE host
pnpm exec tsdown --config-loader tsx --env.DSH_BUILD_FACE client
pnpm --filter @deepseek-ai/dsh-web-frontend run build
```

4. 再运行 `install.ps1`（安装技能 + CSS）

## 依赖说明

- 源码补丁新增依赖：`dompurify`、`mermaid`（在 primitives 的 package.json 里）
- 安全性：HTML 走 DOMPurify 白名单消毒（无 script/iframe/style 注入风险）；mermaid `securityLevel: 'strict'`

## 免责声明

本包为社区美化扩展，修改的是本地编译产物；DSH 官方更新后需重新执行 `install.ps1`（CSS）并重建（HTML 渲染）。
