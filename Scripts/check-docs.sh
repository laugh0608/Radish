#!/usr/bin/env bash

set -euo pipefail

script_directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repository_root="$(cd -- "${script_directory}/.." && pwd)"

cd "${repository_root}"

if [[ ! -d Docs ]]; then
  echo "[check-docs] 未找到 Docs/ 目录。" >&2
  exit 1
fi

if [[ ! -f Docs/STANDARDS.md ]]; then
  echo "[check-docs] 缺少文档编写标准：Docs/STANDARDS.md" >&2
  exit 1
fi

community_documents=(
  README.md
  SECURITY.md
  CONTRIBUTING.md
  CODE_OF_CONDUCT.md
  AGENTS.md
  CLAUDE.md
  LICENSE
)

for document_path in "${community_documents[@]}"; do
  if [[ ! -f "${document_path}" ]]; then
    echo "[check-docs] 缺少根目录治理文档：${document_path}" >&2
    exit 1
  fi
done

echo "[check-docs] 检查 CLAUDE.md 根入口指针。"
if ! printf '# Claude Code Entry\n\nSee @AGENTS.md\n' | cmp -s - CLAUDE.md; then
  echo "[check-docs] CLAUDE.md 必须严格等于三行指针模板（# Claude Code Entry / 空行 / See @AGENTS.md）。" >&2
  exit 1
fi

echo "[check-docs] 检查 Docs/ 与根目录治理文档的 UTF-8、BOM、疑似乱码、换行和文本卫生。"
{
  find Docs -type f -print0
  printf '%s\0' "${community_documents[@]}"
} | node Scripts/check-repo-hygiene.mjs --stdin-z --skip-document-length-warnings

echo "[check-docs] 检查 Markdown 本地相对链接。"
{
  find Docs -type f -name '*.md' -print0
  printf '%s\0' README.md SECURITY.md CONTRIBUTING.md CODE_OF_CONDUCT.md AGENTS.md CLAUDE.md
} | node Scripts/check-markdown-links.mjs --stdin-z

echo "[check-docs] 检查 Docs/ Markdown Frontmatter 受控值。"
node Scripts/check-doc-frontmatter.mjs
