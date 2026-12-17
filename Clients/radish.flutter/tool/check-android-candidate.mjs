// 只读核对本机双实例验收用的 Release APK。工具来自 Android SDK Build Tools 和系统 unzip。
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { readFileSync, realpathSync } from 'node:fs';
import { join } from 'node:path';

const [, , path, gateway, expectedDigest] = process.argv;
if (!path || !gateway || process.argv.length > 5 ||
    (expectedDigest !== undefined && !/^[0-9a-f]{64}$/.test(expectedDigest))) {
  throw new Error('用法为 node tool/check-android-candidate.mjs <apk> <HTTPS origin> [sha256]');
}
const origin = new URL(gateway);
assert.equal(origin.protocol, 'https:');
assert.equal(origin.origin, gateway, '请输入不带路径的规范地址');
const apk = realpathSync(path);
const digest = createHash('sha256').update(readFileSync(apk)).digest('hex');
if (expectedDigest !== undefined) assert.equal(digest, expectedDigest, 'APK 与冻结候选不符');

const tools = process.env.ANDROID_BUILD_TOOLS ?? '';
const run = (tool, ...args) => execFileSync(join(tools, tool), args, { encoding: 'utf8' });
const signature = run('apksigner', 'verify', '--verbose', '--print-certs', apk);
assert.match(signature, /^Number of signers: 1$/m);
const signer = signature.match(/certificate SHA-256 digest: ([a-f0-9]{64})/i)?.[1];
assert.ok(signer, '缺少签名证书摘要');
run('zipalign', '-c', '-P', '16', '4', apk);

const info = run('aapt2', 'dump', 'badging', apk);
const version = readFileSync(new URL('../pubspec.yaml', import.meta.url), 'utf8')
  .match(/^version:\s*(\S+)/m)?.[1];
const pkg = info.match(/^package: name='com\.radish\.client' versionCode='(\d+)' versionName='([^']+)'/m);
assert.ok(pkg && version, '缺少预期的包名或版本');
assert.equal(pkg[2] + '+' + pkg[1], version);
assert.match(info, /^application-label:'Radish'$/m);
assert.match(info, /^uses-permission: name='android\.permission\.INTERNET'/m);
assert.ok(!/^application-debuggable/m.test(info), '验收包不可调试');

const manifest = run('aapt2', 'dump', 'xmltree', apk, '--file', 'AndroidManifest.xml');
// aapt2 用缩进标识节点边界。不要把其他 Activity 或不同 intent-filter 的属性拼在一起。
function elements(tree, name) {
  const lines = tree.split('\n');
  const result = [];
  for (const [index, line] of lines.entries()) {
    const tag = line.trimStart();
    if (!tag.startsWith('E: ' + name + ' ')) continue;
    const indent = line.length - tag.length;
    let end = index + 1;
    while (end < lines.length && lines[end].search(/\S/) > indent) end++;
    result.push(lines.slice(index, end).join('\n'));
  }
  return result;
}
const [application] = elements(manifest, 'application');
assert.match(application, /:allowBackup\([^)]+\)=false/);
const main = elements(application, 'activity')
  .find((part) => part.includes('="com.radish.client.MainActivity"'));
assert.ok(main, '缺少 MainActivity');
assert.match(main, /:exported\([^)]+\)=true/);
assert.match(main, /:launchMode\([^)]+\)=1\b/); // singleTop
assert.ok(elements(main, 'meta-data').some((meta) =>
  meta.includes('="flutter_deeplinking_enabled"') && /:value\([^)]+\)=false/.test(meta)
), 'Flutter 默认深链分发未关闭');
const callbacks = elements(main, 'intent-filter');
assert.ok(callbacks.some((filter) =>
  ['android.intent.action.VIEW', 'android.intent.category.DEFAULT', 'android.intent.category.BROWSABLE']
    .every((value) => filter.includes('="' + value + '"')) &&
  elements(filter, 'data').some((data) =>
    /:scheme\([^)]+\)="radish"/.test(data) && /:host\([^)]+\)="oidc"/.test(data))
), '缺少浏览器 OIDC 回调入口');

// AOT 标记只作为构建交叉检查。实际请求去向和证书校验须在设备上验证。
const entries = new Set(execFileSync('unzip', ['-Z1', apk], { encoding: 'utf8' }).split('\n'));
for (const abi of ['arm64-v8a', 'armeabi-v7a', 'x86_64']) {
  const prefix = 'lib/' + abi + '/';
  assert.ok(entries.has(prefix + 'libflutter.so'), abi + ' 缺少 Flutter 引擎');
  const aot = execFileSync('unzip', ['-p', apk, prefix + 'libapp.so'], { maxBuffer: 64 * 1024 * 1024 });
  for (const marker of [gateway, 'radish://oidc/callback', 'radish://oidc/logout-complete']) {
    const start = aot.indexOf(marker);
    const next = aot[start + marker.length];
    assert.ok(start >= 0 && !(next >= 0x21 && next <= 0x7e), abi + ' 缺少 AOT 标记 ' + marker);
  }
}
console.log('com.radish.client', version, gateway);
console.log('签名证书 SHA-256', signer);
console.log('APK SHA-256', digest);
