import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

import { findBrokenMarkdownLinks } from './check-markdown-links.mjs';
import { checkBuiltInDocSlugs } from './check-repository-markdown.mjs';

function writeFixture(rootDir, relativePath, content) {
  const filePath = path.join(rootDir, relativePath);
  fs.mkdirSync(path.dirname(filePath), { recursive: true });
  fs.writeFileSync(filePath, content, 'utf8');
}

function createFixture(t) {
  const rootDir = fs.mkdtempSync(path.join(os.tmpdir(), 'radish-markdown-links-'));
  t.after(() => fs.rmSync(rootDir, { recursive: true, force: true }));
  return rootDir;
}

test('检查有效的文档、目录、图片与引用式相对链接', (t) => {
  const rootDir = createFixture(t);
  writeFixture(rootDir, 'README.md', [
    '[指南](Docs/guide.md)',
    '[文档目录](Docs/)',
    '![图片](Docs/image.png)',
    '[引用][guide]',
    '[guide]: ./Docs/guide.md#section',
    '[外部](https://example.com/docs)',
    '[站内路由](/guide/example)',
    '@[示例用户](userId)',
    '```md',
    '[代码示例](missing.md)',
    '```',
  ].join('\n'));
  writeFixture(rootDir, 'Docs/guide.md', '# Guide\n');
  writeFixture(rootDir, 'Docs/image.png', 'fixture');

  const result = findBrokenMarkdownLinks({ rootDir, filePaths: ['README.md'] });

  assert.equal(result.checkedFileCount, 1);
  assert.equal(result.checkedLinkCount, 4);
  assert.deepEqual(result.failures, []);
});

test('报告不存在和越出仓库边界的本地目标', (t) => {
  const rootDir = createFixture(t);
  writeFixture(rootDir, 'Docs/guide.md', [
    '[缺失](./missing.md)',
    '[越界](../../outside.md)',
  ].join('\n'));

  const result = findBrokenMarkdownLinks({ rootDir, filePaths: ['Docs/guide.md'] });

  assert.equal(result.checkedLinkCount, 2);
  assert.equal(result.failures.length, 2);
  assert.ok(result.failures[0].includes('本地链接目标不存在'));
  assert.ok(result.failures[1].includes('链接越出仓库边界'));
});

test('全仓检查覆盖受跟踪和新增文档，并保留 Docs 与根治理文件', (t) => {
  const rootDir = createFixture(t);
  // 从钩子或临时 index 运行自测时，Git 的读写也只指向测试仓库。
  const env = Object.fromEntries(Object.entries(process.env).filter(([name]) => !name.startsWith('GIT_')));
  const git = (...args) => execFileSync('git', args, { cwd: rootDir, stdio: 'ignore', env });
  const checker = fileURLToPath(new URL('./check-repository-markdown.mjs', import.meta.url));
  const check = () => spawnSync(process.execPath, [checker, 'AGENTS.md', 'LICENSE'], {
    cwd: rootDir, encoding: 'utf8', env,
  });
  git('init');
  writeFixture(rootDir, 'Client/README.md', '[正常](../Docs/guide.md)');
  writeFixture(rootDir, 'removed.md', '');
  git('add', 'Client/README.md', 'removed.md');
  fs.unlinkSync(path.join(rootDir, 'removed.md'));
  writeFixture(rootDir, '.gitignore', 'ignored/\nDocs/\nAGENTS.md\n');
  writeFixture(rootDir, 'Docs/guide.md', '# Guide');
  writeFixture(rootDir, 'AGENTS.md', '根治理文档');
  writeFixture(rootDir, '.github/新 文档.MD', '[缺失](./missing.md)');
  writeFixture(rootDir, 'ignored/fake.md', '[忽略](./missing.md)');

  const broken = check();
  assert.equal(broken.status, 1);
  assert.match(broken.stderr, /\.github\/新 文档\.MD:1: 本地链接目标不存在/u);
  assert.doesNotMatch(broken.stderr, /removed\.md|ignored\/fake\.md/u);

  writeFixture(rootDir, '.github/新 文档.MD', '[修复](../Docs/guide.md)');
  const valid = check();
  assert.equal(valid.status, 0, valid.stderr);
  assert.match(valid.stdout, /4 个 Markdown 文件、2 个本地相对链接/u);

  writeFixture(rootDir, 'Docs/guide/index.md', '# Duplicate');
  const conflict = check();
  assert.equal(conflict.status, 1);
  assert.match(conflict.stderr, /pathKey 冲突/u);
});

test('识别本机盘符、文件 URI、主目录与编码路径，保留站内链接', (t) => {
  const rootDir = createFixture(t);
  const invalid = [
    '[旧盘符](/D:/Code/repo/file.md)',
    '[盘符](c:\\dev\\file.md)',
    '![图片](file:///var/log/screen.png)',
    '[reference]: <FILE:/Users/me/project notes.md>',
    '<file:///Users/me/project.md>',
    '[路径](<file:///var/tmp/demo.md>)',
    '[Mac](/Users/me/work.md#abc)',
    '[Linux](/home/me/work.md)',
    '[主目录](~/work.md)',
    '[编码](%2FD%3A%2Fwork%2Fnotes.md)',
    '[临时](/private/tmp/demo.md)',
  ];
  writeFixture(rootDir, 'a.md', [
    ...invalid,
    '[路由](/forum/post/pst_example)',
    '[文档](/guide/operations-runbook#faq)',
    '[站内链接](/users/profile)',
    '[协议相对](//cdn.example.org/docs.md)',
    '[本地服务](https://localhost:5000/scalar)',
    '[网页](https://example.org/Users/me/demo.md)',
    '[标题](#abc)',
  ].join('\n'));
  const { failures, checkedLinkCount } = findBrokenMarkdownLinks({ rootDir, filePaths: ['a.md'] });
  assert.equal(checkedLinkCount, 0);
  assert.equal(failures.length, invalid.length);
  failures.forEach((failure, index) => assert.ok(failure.startsWith('a.md:' + (index + 1) + ': 链接使用本机路径')));
});

test('跳过行内代码、缩进和不同长度的代码围栏，继续校验正文与图片链接', (t) => {
  const rootDir = createFixture(t);
  writeFixture(rootDir, 'a.md', [
    '例子 `[路径](/D:/dev/a.md)` 和 ``[示例](missing.md)``',
    '    [缩进](/Users/example/notes.md)',
    '````markdown',
    '```sh',
    '[无效](missing.md)',
    '```',
    '[仍在围栏内](file:///a.md)',
    '````',
    '> ~~~text',
    '> [引用中的代码](/home/example/notes.md)',
    '> ~~~',
    '> [`正文`](./missing.md)',
    '![括号](./notes(test).png)',
    '[空格](<./new file.md> "标题")',
  ].join('\n'));
  writeFixture(rootDir, 'notes(test).png', 'image');
  writeFixture(rootDir, 'new file.md', '');
  const { failures, checkedLinkCount } = findBrokenMarkdownLinks({ rootDir, filePaths: ['a.md'] });
  assert.equal(checkedLinkCount, 3);
  assert.equal(failures.length, 1);
  assert.match(failures[0], /^a\.md:12: 本地链接目标不存在/u);
});

test('识别列表续行和引用边界，独立缩进代码中的列表不触发检查', (t) => {
  const rootDir = createFixture(t);
  writeFixture(rootDir, 'a.md', [
    '    - [缩进示例](missing.md)',
    '',
    '1. 有序列表',
    '    [续行](./list.md)',
    '    - [嵌套列表](./nested.md)',
    '      ~~~text',
    '      [代码](missing.md)',
    '      ~~~',
    '',
    '> ~~~text',
    '> [引用里的代码](missing.md)',
    '',
    '[引用外](./outside.md)',
  ].join('\n'));
  const { failures } = findBrokenMarkdownLinks({ rootDir, filePaths: ['a.md'] });
  assert.deepEqual(failures.map((error) => error.split(':')[1]), ['4', '5', '13']);
});

test('校验嵌套括号、跨行目标和引用定义，保留代码示例及诊断行号', (t) => {
  const rootDir = createFixture(t);
  writeFixture(rootDir, 'a.md', [
    '[嵌套](./foo(bar(baz)).md "标题") 和 [图片](./foo(bar).png)',
    '[跨行](',
    '  file:///Users/me/doc.md',
    ')',
    '[定义]:',
    '  <./missing file.md>',
    '[转义](./ok\\(file\\).md)',
    '[有效](',
    '  ./ok(file).md "换行")',
  ].join('\n'));
  writeFixture(rootDir, 'ok(file).md', '正文');
  writeFixture(rootDir, 'foo(bar).png', '图片');
  const { failures, checkedLinkCount } = findBrokenMarkdownLinks({ rootDir, filePaths: ['a.md'] });
  assert.equal(checkedLinkCount, 5);
  assert.equal(failures.length, 3);
  assert.match(failures[0], /foo\(bar\(baz\)\)\.md/u);
  assert.match(failures[1], /a\.md:2: 链接使用本机路径/u);
  assert.match(failures[2], /a\.md:5: 本地链接目标不存在/u);
});

test('内置文档仅收录 Docs 下的 *.md，跳过 README，已有父页不会重复生成目录', () => {
  const result = checkBuiltInDocSlugs([
    'README.md', 'Docs/README.md', 'Docs/ignored/readme.md', 'Docs/ignored/file.markdown',
    'Docs/index.md', 'Docs/guide/INDEX.md', 'Docs/guide/setup.md',
    'Docs/records.md', 'Docs/records/year/day.md',
  ]);
  assert.deepEqual(result, { pageCount: 5, directoryCount: 1, slugCount: 6, failures: [] });
});

test('在大小写不敏感的 pathKey 覆盖前报告两份文件', () => {
  const { failures } = checkBuiltInDocSlugs(['Docs/Guide.md', 'Docs/guide/index.md']);
  assert.equal(failures.length, 1);
  assert.match(failures[0], /pathKey.*Docs\/Guide\.md.*Docs\/guide\/index\.md/u);
});

test('内置 slug 覆盖根 index、符号折叠、空值与 80 字符截断后去尾横线', () => {
  const label = 'a'.repeat(79);
  const { failures } = checkBuiltInDocSlugs([
    'Docs/index.md', 'Docs/-index-.md',
    'Docs/guide/One__Two & three.md', 'Docs/guide-one-two-three.md',
    'Docs/中文.md', 'Docs/' + label + '.md', 'Docs/' + label + '-extra.md',
  ]);
  assert.equal(failures.length, 4);
  assert.match(failures[0], /slug 冲突 index，/u);
  assert.match(failures[1], /slug 冲突 guide-one-two-three，/u);
  assert.match(failures[2], /中文\.md.*slug 为空/u);
  assert.match(failures[3], /slug 冲突 a{79}，/u);
});

test('生成目录也参加 slug 冲突检查，包括目录与文件、目录与目录', () => {
  const { failures } = checkBuiltInDocSlugs([
    'Docs/user-guide.md', 'Docs/user/guide/install.md',
    'Docs/how_to/start.md', 'Docs/how-to/finish.md',
  ]);
  assert.equal(failures.length, 2);
  assert.match(failures[0], /Docs\/user-guide\.md.*Docs\/user\/guide\/（生成目录）/u);
  assert.match(failures[1], /Docs\/how_to\/（生成目录）.*Docs\/how-to\/（生成目录）/u);
});
