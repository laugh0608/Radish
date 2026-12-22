import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import process from 'node:process';
import { pathToFileURL } from 'node:url';

import { findBrokenMarkdownLinks } from './check-markdown-links.mjs';

function collectRepositoryMarkdown(rootDir, requiredFiles) {
  // 采用当前工作树。ls-files --cached 也会列出已在磁盘删除、尚未暂存删除的路径。
  const listed = execFileSync('git', [
    'ls-files', '-z', '--cached', '--others', '--exclude-standard', '--', ':(icase)*.md',
  ], { cwd: rootDir, encoding: 'utf8' });
  const files = new Set(listed.split('\0').filter((file) => file && fs.existsSync(path.join(rootDir, file))));

  // 保留原检查范围。内置文档同步按 Docs 实际目录枚举，不读取 Git 忽略规则。
  for (const file of requiredFiles) {
    if (/\.md$/iu.test(file)) files.add(file);
  }
  const docsDir = path.join(rootDir, 'Docs');
  for (const entry of fs.readdirSync(docsDir, { recursive: true, withFileTypes: true })) {
    if (entry.isFile() && /\.md$/iu.test(entry.name)) {
      files.add(path.relative(rootDir, path.join(entry.parentPath, entry.name)).replaceAll('\\', '/'));
    }
  }
  return [...files].sort();
}

// 对齐 WikiDocumentService.BuiltIn.cs 的 BuildBuiltInSlug 和 WikiDocumentService.cs 的 BuildSlug。
function builtInSlug(pathKey) {
  if (!pathKey.trim()) return 'index';
  return pathKey.trim().toLowerCase()
    .replace(/[^a-z0-9]+/gu, '-')
    .replace(/^-|-$/gu, '')
    .slice(0, 80)
    .replace(/-$/u, '');
}

export function checkBuiltInDocSlugs(filePaths) {
  const descriptors = new Map();
  const failures = [];
  for (const file of new Set(filePaths)) {
    // 服务端枚举 *.md，不因链接解析也支持 .markdown 而扩展扫描范围。
    if (!file.startsWith('Docs/') || !file.endsWith('.md') || /\/README\.md$/iu.test(file)) continue;
    const relative = file.slice('Docs/'.length);
    const pathKey = relative.replace(/(?:^|\/)index\.md$|\.md$/iu, '');
    const key = pathKey.toLowerCase();
    const previous = descriptors.get(key);
    if (previous) {
      failures.push(`内置文档 pathKey 冲突 ${JSON.stringify(pathKey)}，${previous.source} 与 ${file}`);
      continue;
    }
    descriptors.set(key, { pathKey, source: file });
  }

  // 先收齐所有真实页面，再为缺失的祖先生成目录。已有同路径页面时不重复生成。
  const pageCount = descriptors.size;
  for (const { pathKey } of [...descriptors.values()]) {
    const segments = pathKey.split('/');
    segments.pop();
    while (segments.length) {
      const directory = segments.join('/');
      const key = directory.toLowerCase();
      if (!descriptors.has(key)) {
        descriptors.set(key, { pathKey: directory, source: `Docs/${directory}/（生成目录）` });
      }
      segments.pop();
    }
  }

  const slugs = new Map();
  for (const { pathKey, source } of descriptors.values()) {
    const slug = builtInSlug(pathKey);
    if (!slug) {
      failures.push(`${source} 归一化后的内置文档 slug 为空。`);
    } else if (slugs.has(slug)) {
      failures.push(`内置文档 slug 冲突 ${slug}，${slugs.get(slug)} 与 ${source}`);
    } else {
      slugs.set(slug, source);
    }
  }
  return { pageCount, directoryCount: descriptors.size - pageCount, slugCount: slugs.size, failures };
}

function main() {
  const rootDir = process.cwd();
  const filePaths = collectRepositoryMarkdown(rootDir, process.argv.slice(2));
  const links = findBrokenMarkdownLinks({ rootDir, filePaths });
  const builtIn = checkBuiltInDocSlugs(filePaths);
  console.log(`[markdown-links] 已检查 ${links.checkedFileCount} 个 Markdown 文件、${links.checkedLinkCount} 个本地相对链接。`);
  console.log(`[built-in-docs] 已检查 ${builtIn.pageCount} 个文档路径、${builtIn.directoryCount} 个生成目录，得到 ${builtIn.slugCount} 个不同 slug。`);
  for (const failure of [...links.failures, ...builtIn.failures]) {
    console.error(`- ${failure}`);
    process.exitCode = 1;
  }
}

if (process.argv[1] && pathToFileURL(path.resolve(process.argv[1])).href === import.meta.url) {
  main();
}
