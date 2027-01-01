// 只读检查本地 ad-hoc 候选。对同一包重复执行时可传入第一次输出的摘要。
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { lstatSync, readdirSync, readFileSync, readlinkSync, realpathSync } from 'node:fs';
import { join, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const [, , mode, expectedDigest, restoredApp] = process.argv;
if (!['Debug', 'Release'].includes(mode) || process.argv.length > 5 ||
    (expectedDigest !== undefined && !/^[0-9a-f]{64}$/.test(expectedDigest))) {
  throw new Error('用法为 node tool/check-macos-candidate.mjs Debug|Release [sha256 [解包后的 Radish.app 路径]]');
}

const root = fileURLToPath(new URL('../', import.meta.url));
const app = realpathSync(restoredApp ?? join(root, 'build/macos/Build/Products', mode, 'Radish.app'));
const archs = mode === 'Release' ? ['arm64', 'x86_64'] : [process.arch === 'arm64' ? 'arm64' : 'x86_64'];
const run = (cmd, ...args) => execFileSync(cmd, args, { encoding: 'utf8' }).trim();
const info = JSON.parse(run('/usr/bin/plutil', '-convert', 'json', '-o', '-', join(app, 'Contents/Info.plist')));
const version = readFileSync(join(root, 'pubspec.yaml'), 'utf8').match(/^version:\s*(\S+)/m)?.[1];
assert.equal(info.CFBundleIdentifier, 'com.radish.client');
assert.equal(info.CFBundleShortVersionString + '+' + info.CFBundleVersion, version);
assert.equal(info.LSMinimumSystemVersion, '13.0');
assert.ok(info.CFBundleURLTypes.some((type) => type.CFBundleURLSchemes.includes('radish')));
run('/usr/bin/codesign', '--verify', '--strict', '--deep', '--all-architectures', app);

for (const arch of archs) {
  const signature = spawnSync('/usr/bin/codesign',
    ['--display', '--verbose=2', '--architecture', arch, '--entitlements', '-', '--xml', app],
    { encoding: 'utf8' });
  assert.equal(signature.status, 0, signature.stderr);
  assert.match(signature.stderr, /^Signature=adhoc$/m);
  const rights = JSON.parse(execFileSync('/usr/bin/plutil',
    ['-convert', 'json', '-o', '-', '--', '-'], { input: signature.stdout, encoding: 'utf8' }));
  assert.equal(rights['com.apple.security.app-sandbox'], true);
  assert.equal(rights['com.apple.security.network.client'], true);
  if (mode === 'Release') {
    assert.ok(!rights['com.apple.security.network.server'] && !rights['com.apple.security.cs.allow-jit']);
  }
}

const manifest = JSON.parse(readFileSync(join(app,
  'Contents/Frameworks/App.framework/Resources/flutter_assets/NativeAssetsManifest.json'), 'utf8'));
const nativeFiles = new Set(['Contents/MacOS/' + info.CFBundleExecutable,
  'Contents/Frameworks/App.framework/App', 'Contents/Frameworks/FlutterMacOS.framework/FlutterMacOS']);
for (const arch of archs) {
  const target = arch === 'arm64' ? 'macos_arm64' : 'macos_x64';
  const assets = manifest['native-assets'][target];
  assert.ok(assets, '缺少原生资产清单 ' + target);
  for (const [kind, path] of Object.values(assets)) {
    assert.equal(kind, 'absolute');
    nativeFiles.add('Contents/Frameworks/' + path);
  }
}

// 包含相对路径、权限、符号链接指向和每个文件的内容摘要。忽略时间与机器路径。
const digest = createHash('sha256');
const checked = new Set();
function visit(relative) {
  const full = join(app, relative);
  const stat = lstatSync(full);
  let value;
  if (stat.isDirectory()) {
    for (const child of readdirSync(full).sort()) visit(join(relative, child));
  } else if (stat.isSymbolicLink()) {
    assert.ok(realpathSync(full).startsWith(app + sep), '链接超出应用包 ' + relative);
    value = readlinkSync(full);
  } else {
    assert.ok(stat.isFile(), '无法核对文件 ' + relative);
    const bytes = readFileSync(full);
    value = createHash('sha256').update(bytes).digest('hex');
    // AOT App.framework 可能没有可执行位，不能只按权限枚举。
    if (/^Mach-O\b/.test(run('/usr/bin/file', '-b', full))) {
      const targets = [];
      for (const arch of archs) {
        run('/usr/bin/xcrun', 'lipo', full, '-verify_arch', arch);
        const build = run('/usr/bin/xcrun', 'vtool', '-arch', arch, '-show-build', full);
        const minimum = build.match(/\bminos\s+([\d.]+)/)?.[1];
        assert.match(build, /platform MACOS\b/);
        assert.ok(minimum && minimum.localeCompare(info.LSMinimumSystemVersion, 'en', { numeric: true }) <= 0,
          relative + ' ' + arch + ' 的系统下限异常 ' + minimum);
        if (relative === 'Contents/MacOS/' + info.CFBundleExecutable) {
          assert.equal(minimum, info.LSMinimumSystemVersion);
        }
        targets.push(arch + '@' + minimum);
      }
      checked.add(full);
      console.log(relative, targets.join(' '));
    }
  }
  digest.update(JSON.stringify([relative, stat.mode, value]) + '\n');
}
visit('');
for (const path of nativeFiles) {
  assert.ok(checked.has(realpathSync(join(app, path))), '未核验原生资产 ' + path);
}
const actual = digest.digest('hex');
if (expectedDigest !== undefined) assert.equal(actual, expectedDigest, '候选应用内容已改变');
console.log(mode, info.CFBundleIdentifier, version, 'macOS ' + info.LSMinimumSystemVersion + '+');
console.log('SHA-256', actual);
