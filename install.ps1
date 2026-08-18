# =====================================================================
# dsh-answer-ui 一键安装脚本
# 作用：1) 安装排版技能 ppt-reply-design；2) 把主题/组件 CSS 应用到前端
# 用法：pwsh -File install.ps1
# 注意：完整效果需要 DSH 已打过 HTML 渲染源码补丁（见 patches/ 与 README）
# =====================================================================
$ErrorActionPreference = 'Stop'
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path

# 1. 安装技能到用户级目录（所有会话/项目可见）
$skillHome = Join-Path $env:USERPROFILE '.dsh\skills\ppt-reply-design'
New-Item -ItemType Directory -Path $skillHome -Force | Out-Null
Copy-Item (Join-Path $scriptDir 'SKILL.md') (Join-Path $skillHome 'SKILL.md') -Force
Write-Host "[OK] 技能已安装到 $skillHome" -ForegroundColor Green

# 2. 应用 CSS 到被服务的前端样式表
$assetsDir = Join-Path $env:USERPROFILE '.dsh\profiles\node_modules\@deepseek-ai\dsh-web-frontend\dist\assets'
if (-not (Test-Path $assetsDir)) {
    Write-Host "[x] 未找到前端目录: $assetsDir" -ForegroundColor Red
    Write-Host "    请先启动过一次 dsh web（生成 profile 依赖），再重新运行本脚本。"
    exit 1
}
$target = Get-ChildItem $assetsDir -Filter 'index-*.css' -File | Select-Object -First 1
if (-not $target) {
    Write-Host "[x] 未找到 index-*.css" -ForegroundColor Red
    exit 1
}

$content = [System.IO.File]::ReadAllText($target.FullName, [System.Text.Encoding]::UTF8)
if ($content.Contains('.r-cover') -and $content.Contains('body[data-ds-dark-theme] .h-card')) {
    Write-Host "[i] CSS 已应用，跳过: $($target.Name)" -ForegroundColor Green
} else {
    $all = [System.Collections.Generic.List[byte]]::new()
    $all.AddRange([System.IO.File]::ReadAllBytes($target.FullName))
    $all.Add(10)
    $all.AddRange([System.IO.File]::ReadAllBytes((Join-Path $scriptDir 'css\answer-ui.css')))
    [System.IO.File]::WriteAllBytes($target.FullName, $all.ToArray())
    Write-Host "[OK] CSS 已应用到 $($target.Name)" -ForegroundColor Green
}

Write-Host ""
Write-Host "[OK] 安装完成。请在浏览器 Ctrl+F5 硬刷新。"
Write-Host "[注意] 若本机 DSH 未打过 HTML 渲染补丁（patches/ 目录），"
Write-Host "       组件无法渲染——请按 README 先应用源码补丁并重新构建前端。"
