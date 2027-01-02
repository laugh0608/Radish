import fs from 'node:fs';
import path from 'node:path';
import process from 'node:process';
import { pathToFileURL } from 'node:url';

const VALID_MAINTENANCE = new Set(['frozen', 'living', 'normative']);
const VALID_STATUS = new Set(['open', 'partial', 'done', 'blocked', 'closed']);
const STATUS_REQUIRING_NOTE = new Set(['partial', 'blocked']);
const VALID_AUTHORITY = new Set(['reference']);
const VALID_PROJECT_LIFECYCLE = new Set(['active', 'maintenance', 'paused', 'frozen']);
const LIFECYCLE_REQUIRING_NOTE = new Set(['paused', 'frozen']);
const IGNORED_DIRECTORIES = new Set(['node_modules', '.vitepress']);

export function parseFrontmatter(content) {
  if (!content.startsWith('---\n')) {
    return null;
  }

  const lines = content.split('\n');
  let closingIndex = -1;
  for (let index = 1; index < lines.length; index += 1) {
    if (lines[index] === '---') {
      closingIndex = index;
      break;
    }
  }

  if (closingIndex === -1) {
    return null;
  }

  const fields = new Map();
  for (let index = 1; index < closingIndex; index += 1) {
    const match = lines[index].match(/^([A-Za-z][A-Za-z0-9_-]*):(.*)$/u);
    if (!match) {
      continue;
    }

    const key = match[1];
    const trimmedRaw = match[2].trim();
    const isQuoted =
      trimmedRaw.length >= 2 &&
      ((trimmedRaw.startsWith('"') && trimmedRaw.endsWith('"')) ||
        (trimmedRaw.startsWith("'") && trimmedRaw.endsWith("'")));
    const value = isQuoted
      ? trimmedRaw.slice(1, -1).trim()
      : trimmedRaw === '~' || trimmedRaw.toLowerCase() === 'null'
        ? ''
        : trimmedRaw;

    fields.set(key, value);
  }

  return fields;
}

export function validateFrontmatterFields(relativePath, fields) {
  const failures = [];
  if (!fields) {
    return failures;
  }

  if (fields.has('maintenance')) {
    const value = fields.get('maintenance');
    if (!VALID_MAINTENANCE.has(value)) {
      failures.push(
        `${relativePath}: frontmatter maintenance 取值无效 (${JSON.stringify(value)})，允许值：frozen | living | normative。`
      );
    }
  }

  if (fields.has('status')) {
    const value = fields.get('status');
    if (!VALID_STATUS.has(value)) {
      failures.push(
        `${relativePath}: frontmatter status 取值无效 (${JSON.stringify(value)})，允许值：open | partial | done | blocked | closed。`
      );
    } else if (STATUS_REQUIRING_NOTE.has(value)) {
      const note = fields.get('statusNote') ?? '';
      if (!fields.has('statusNote') || note.length === 0) {
        failures.push(
          `${relativePath}: frontmatter status 为 "${value}" 时，statusNote 必须存在且非空。`
        );
      }
    }
  }

  if (fields.has('statusNote')) {
    const note = fields.get('statusNote');
    if (!fields.has('status')) {
      failures.push(
        `${relativePath}: frontmatter 存在 statusNote 时，必须同时声明 status。`
      );
    }
    if (note.length === 0) {
      failures.push(
        `${relativePath}: frontmatter statusNote 不能为空字符串；无补充请省略整行。`
      );
    }
  }

  if (fields.has('authority')) {
    const value = fields.get('authority');
    if (!VALID_AUTHORITY.has(value)) {
      failures.push(
        `${relativePath}: frontmatter authority 取值无效 (${JSON.stringify(value)})，仅允许 "reference" 或省略。`
      );
    }
  }

  if (fields.has('projectLifecycle')) {
    const value = fields.get('projectLifecycle');
    if (!VALID_PROJECT_LIFECYCLE.has(value)) {
      failures.push(
        `${relativePath}: frontmatter projectLifecycle 取值无效 (${JSON.stringify(value)})，允许值：active | maintenance | paused | frozen。`
      );
    } else if (LIFECYCLE_REQUIRING_NOTE.has(value)) {
      const note = fields.get('lifecycleNote') ?? '';
      if (!fields.has('lifecycleNote') || note.length === 0) {
        failures.push(
          `${relativePath}: frontmatter projectLifecycle 为 "${value}" 时，lifecycleNote 必须存在且非空。`
        );
      }
    }
  }

  if (fields.has('lifecycleNote')) {
    const note = fields.get('lifecycleNote');
    if (!fields.has('projectLifecycle')) {
      failures.push(
        `${relativePath}: frontmatter 存在 lifecycleNote 时，必须同时声明 projectLifecycle。`
      );
    }
    if (note.length === 0) {
      failures.push(
        `${relativePath}: frontmatter lifecycleNote 不能为空字符串；无补充请省略整行。`
      );
    }
  }

  return failures;
}

function collectMarkdownFiles(dirPath) {
  const results = [];
  if (!fs.existsSync(dirPath)) {
    return results;
  }

  const stack = [dirPath];
  while (stack.length > 0) {
    const current = stack.pop();
    const entries = fs.readdirSync(current, { withFileTypes: true });
    for (const entry of entries) {
      const fullPath = path.join(current, entry.name);
      if (entry.isDirectory()) {
        if (IGNORED_DIRECTORIES.has(entry.name)) {
          continue;
        }
        stack.push(fullPath);
      } else if (entry.isFile() && entry.name.toLowerCase().endsWith('.md')) {
        results.push(fullPath);
      }
    }
  }

  return results.sort();
}

export function checkDocsFrontmatter({ rootDir = process.cwd(), docsDir = 'docs' } = {}) {
  const failures = [];
  const docsPath = path.resolve(rootDir, docsDir);
  const standardsPath = path.join(docsPath, 'STANDARDS.md');
  if (!fs.existsSync(standardsPath)) {
    failures.push(`${docsDir}/STANDARDS.md: 缺少文档编写标准文件。`);
  }

  const markdownFiles = collectMarkdownFiles(docsPath);
  let frontmatterFileCount = 0;

  for (const filePath of markdownFiles) {
    const relativePath = path.relative(rootDir, filePath).replace(/\\/gu, '/');
    const content = fs.readFileSync(filePath, 'utf8');
    const fields = parseFrontmatter(content);
    if (!fields) {
      continue;
    }

    frontmatterFileCount += 1;
    failures.push(...validateFrontmatterFields(relativePath, fields));
  }

  return {
    checkedFileCount: markdownFiles.length,
    frontmatterFileCount,
    failures,
  };
}

function main() {
  const result = checkDocsFrontmatter({ rootDir: process.cwd(), docsDir: 'docs' });

  if (result.failures.length > 0) {
    console.error('[doc-frontmatter] 检查失败。');
    for (const failure of result.failures) {
      console.error(`- ${failure}`);
    }
    process.exit(1);
  }

  console.log(
    `[doc-frontmatter] 已检查 ${result.checkedFileCount} 个 Markdown 文件（${result.frontmatterFileCount} 个含 frontmatter），受控值校验通过。`
  );
}

const isMainModule = process.argv[1]
  ? pathToFileURL(path.resolve(process.argv[1])).href === import.meta.url
  : false;

if (isMainModule) {
  main();
}
