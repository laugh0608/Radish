import fs from 'node:fs';
import path from 'node:path';
import process from 'node:process';
import { pathToFileURL } from 'node:url';

const args = new Set(process.argv.slice(2));
const repoRoot = process.cwd();
const localDocumentBasenames = new Set([
  'AGENTS.md',
  'CLAUDE.md',
  'CODE_OF_CONDUCT.md',
  'CONTRIBUTING.md',
  'LICENSE',
  'README.md',
  'SECURITY.md',
]);

async function readStdin() {
  const chunks = [];
  for await (const chunk of process.stdin) {
    chunks.push(Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk));
  }
  return Buffer.concat(chunks);
}

async function getCandidateFiles() {
  const fileArgs = process.argv.slice(2).filter((arg) => !arg.startsWith('--'));
  if (fileArgs.length > 0) {
    return fileArgs;
  }

  const stdin = process.stdin.isTTY ? Buffer.alloc(0) : await readStdin();
  const files = args.has('--stdin-z')
    ? stdin.toString('utf8').split('\0')
    : stdin.toString('utf8').split(/\r?\n/u);

  return files.map((file) => file.trim()).filter(Boolean);
}

function normalizeDestination(rawDestination) {
  let destination = rawDestination.trim();
  if (destination.startsWith('<') && destination.endsWith('>')) {
    destination = destination.slice(1, -1).trim();
  }

  destination = destination.replace(/\\([\\()])/gu, '$1');
  const suffixIndex = destination.search(/[?#]/u);
  if (suffixIndex >= 0) {
    destination = destination.slice(0, suffixIndex);
  }

  try {
    return decodeURIComponent(destination);
  } catch {
    return destination;
  }
}

function isCheckableLocalPath(destination) {
  if (
    destination.length === 0 ||
    destination.startsWith('#') ||
    destination.startsWith('/') ||
    destination.startsWith('\\') ||
    /^[A-Za-z][A-Za-z0-9+.-]*:/u.test(destination)
  ) {
    return false;
  }

  return (
    destination.startsWith('./') ||
    destination.startsWith('../') ||
    destination.startsWith('Docs/') ||
    destination.endsWith('/') ||
    path.extname(destination).length > 0 ||
    localDocumentBasenames.has(destination)
  );
}

function isMachinePath(destination) {
  // 在排除站内路由和协议之前检查。保留普通 /guide/...、//host/... 和 https://localhost/...。
  const value = destination.replaceAll('\\', '/');
  return /^file:/iu.test(value) ||
    /^\/?[a-z]:\//iu.test(value) ||
    destination.startsWith('\\') ||
    /^(?:~[^/]*|\$HOME|\$\{HOME\}|%USERPROFILE%)(?:\/|$)/iu.test(value) ||
    /^\/(?:Users|home|root|private|tmp|Volumes|mnt|opt|var|usr|etc)\//u.test(value);
}

// 仓库卫生检查在安装前端依赖前运行。先去掉引用和列表容器，按容器内的缩进识别代码。
function proseLines(source) {
  const listIndents = [];
  let quoteDepth = 0;
  let fence = '';
  return source.split(/\r?\n/u).map((line) => {
    const quote = line.match(/^(?: {0,3}>[ \t]?)+/u)?.[0] ?? '';
    const depth = quote.split('>').length - 1;
    if (depth !== quoteDepth) {
      listIndents.length = 0;
      fence = '';
      quoteDepth = depth;
    }
    let content = line.slice(quote.length).replace(/^[ \t]+/u, (spaces) => spaces.replaceAll('\t', '    '));
    if (!content.trim()) return '';
    const indent = content.length - content.trimStart().length;
    while (listIndents.length && indent < listIndents.at(-1)) {
      listIndents.pop();
      fence = '';
    }
    content = content.slice(listIndents.at(-1) ?? 0);
    if (!fence) {
      const item = content.match(/^ {0,3}(?:[-*+]|\d{1,9}[.)])[ \t]{1,4}/u);
      if (item) {
        listIndents.push((listIndents.at(-1) ?? 0) + item[0].length);
        content = content.slice(item[0].length);
      }
    }
    if (content.startsWith('    ')) return '';
    const marker = content.match(/^ {0,3}(`{3,}|~{3,})(.*)$/u);
    if (fence) {
      if (marker?.[1].startsWith(fence) && !marker[2].trim()) fence = '';
      return '';
    }
    if (marker) {
      fence = marker[1];
      return '';
    }
    // 保留带代码样式的链接文字，仅跳过代码跨度中的示例链接。
    return content.replace(/(?<![\\`])(`+)(?!`).*?(?<!`)\1(?!`)/gu, ' ');
  });
}

function inlineDestination(line, start) {
  if (line[start] === '<') {
    const end = line.indexOf('>', start + 1);
    return end < 0 ? '' : line.slice(start, end + 1);
  }
  let depth = 0;
  for (let i = start; i < line.length; i++) {
    if (line[i] === '\\') {
      i++;
    } else if (line[i] === '(') {
      depth++;
    } else if (line[i] === ')' && depth > 0) {
      depth--;
    } else if (line[i] === ')' || /\s/u.test(line[i])) {
      return depth === 0 ? line.slice(start, i) : '';
    }
  }
  return '';
}

function collectLineDestinations(line) {
  const destinations = [];
  const inlineLinkPattern = /!?\[[^\]]*\]\(\s*/gu;
  const referenceLinkPattern = /^\s{0,3}\[[^\]]+\]:\s*(<[^>\n]+>|\S+)/u;

  for (const match of line.matchAll(inlineLinkPattern)) {
    const destination = inlineDestination(line, match.index + match[0].length);
    if (destination) destinations.push(destination);
  }

  const referenceMatch = line.match(referenceLinkPattern);
  if (referenceMatch) {
    destinations.push(referenceMatch[1]);
  }

  // 独立的 <file:...> 也会渲染为超链接，避免重复报告 [文本](<file:...>)。
  for (const [uri] of line.matchAll(/<file:[^<>\s]+>/giu)) {
    if (!destinations.includes(uri)) destinations.push(uri);
  }

  return destinations;
}

export function findBrokenMarkdownLinks({ rootDir, filePaths }) {
  const failures = [];
  let checkedLinkCount = 0;
  const uniqueFilePaths = [...new Set(filePaths)].sort();

  for (const filePath of uniqueFilePaths) {
    const normalizedFilePath = filePath.replace(/\\/gu, '/');
    if (path.extname(normalizedFilePath).toLowerCase() !== '.md') {
      continue;
    }

    const sourcePath = path.resolve(rootDir, normalizedFilePath);
    if (!fs.existsSync(sourcePath)) {
      failures.push(`${normalizedFilePath}: 文件不存在，无法检查链接。`);
      continue;
    }

    const lines = proseLines(fs.readFileSync(sourcePath, 'utf8'));
    for (let index = 0; index < lines.length; index++) {
      const lineIndex = index;
      let prose = lines[index];
      if (/\](?:\(|:)\s*$/u.test(prose) && lines[index + 1]) {
        prose += lines[++index].trimStart();
        if (lines[index + 1]?.trim() === ')') prose += lines[++index].trimStart();
      }
      for (const rawDestination of collectLineDestinations(prose)) {
        const destination = normalizeDestination(rawDestination);
        if (isMachinePath(destination)) {
          failures.push(`${normalizedFilePath}:${lineIndex + 1}: 链接使用本机路径：${rawDestination}`);
          continue;
        }
        if (!isCheckableLocalPath(destination)) {
          continue;
        }

        checkedLinkCount += 1;
        const targetPath = path.resolve(path.dirname(sourcePath), destination);
        const relativeToRoot = path.relative(rootDir, targetPath);
        const escapesRepository = relativeToRoot === '..' || relativeToRoot.startsWith(`..${path.sep}`);

        if (escapesRepository) {
          failures.push(`${normalizedFilePath}:${lineIndex + 1}: 链接越出仓库边界：${rawDestination}`);
          continue;
        }

        if (!fs.existsSync(targetPath)) {
          failures.push(`${normalizedFilePath}:${lineIndex + 1}: 本地链接目标不存在：${rawDestination}`);
        }
      }
    }
  }

  return {
    checkedFileCount: uniqueFilePaths.filter((filePath) => path.extname(filePath).toLowerCase() === '.md').length,
    checkedLinkCount,
    failures,
  };
}

async function main() {
  const filePaths = await getCandidateFiles();
  const result = findBrokenMarkdownLinks({ rootDir: repoRoot, filePaths });

  if (result.failures.length > 0) {
    console.error('[markdown-links] 检查失败。');
    for (const failure of result.failures) {
      console.error(`- ${failure}`);
    }
    process.exit(1);
  }

  console.log(
    `[markdown-links] 已检查 ${result.checkedFileCount} 个 Markdown 文件、${result.checkedLinkCount} 个本地相对链接，未发现无效目标。`
  );
}

const isMainModule = process.argv[1]
  ? pathToFileURL(path.resolve(process.argv[1])).href === import.meta.url
  : false;

if (isMainModule) {
  await main();
}
