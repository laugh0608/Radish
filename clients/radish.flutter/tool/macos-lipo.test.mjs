import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const wrapper = fileURLToPath(new URL('../macos/Flutter/BuildTools/lipo', import.meta.url));

test('Flutter 构建校验两个架构，任一缺失都失败，其他操作交给 Xcode', {
  skip: process.platform !== 'darwin',
}, (t) => {
  const dir = mkdtempSync(join(tmpdir(), 'radish lipo '));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const archs = ['arm64', 'x86_64'];
  const thin = archs.map((arch) => {
    const file = join(dir, arch + '.o');
    execFileSync('/usr/bin/xcrun', [
      'clang', '-target', arch + '-apple-macos13.0', '-x', 'c', '-c', '-', '-o', file,
    ], { input: 'int example(void) { return 1; }' });
    execFileSync(wrapper, [file, '-verify_arch', arch]);
    return file;
  });
  const universal = join(dir, 'universal.o');
  execFileSync(wrapper, ['-create', ...thin, '-output', universal]);
  const actual = execFileSync(wrapper, ['-archs', universal], { encoding: 'utf8' });
  assert.deepEqual(actual.trim().split(/\s+/).sort(), archs);
  for (const order of [archs, [...archs].reverse()]) {
    execFileSync(wrapper, [universal, '-verify_arch', ...order]);
    for (const file of thin) {
      const result = spawnSync(wrapper, [file, '-verify_arch', ...order]);
      assert.ifError(result.error);
      assert.equal(result.status, 1);
    }
  }
});
