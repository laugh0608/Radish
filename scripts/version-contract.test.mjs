import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import {
  checkVersionContract,
  parseReleaseRecordMetadata,
  parseReleaseTag,
  syncVersionContract,
} from './version-contract.mjs';

function writeFixtureFile(rootDir, relativePath, contents) {
  const filePath = path.join(rootDir, ...relativePath.split('/'));
  fs.mkdirSync(path.dirname(filePath), { recursive: true });
  fs.writeFileSync(filePath, contents, 'utf8');
}

function createVersionFixture(t) {
  const rootDir = fs.mkdtempSync(path.join(os.tmpdir(), 'radish-version-contract-'));
  t.after(() => fs.rmSync(rootDir, { recursive: true, force: true }));

  writeFixtureFile(rootDir, 'version.json', JSON.stringify({
    schemaVersion: 1,
    productVersion: '26.7.1',
    flutterBuildNumber: 1,
  }));
  for (const relativePath of [
    'package.json',
    'frontend/radish.http/package.json',
    'frontend/radish.client/package.json',
    'frontend/radish.console/package.json',
    'frontend/radish.ui/package.json',
  ]) {
    writeFixtureFile(rootDir, relativePath, JSON.stringify({ version: '26.7.1' }));
  }
  writeFixtureFile(rootDir, 'package-lock.json', JSON.stringify({
    version: '26.7.1',
    packages: {
      '': { version: '26.7.1' },
      'frontend/radish.http': { version: '26.7.1' },
      'frontend/radish.client': { version: '26.7.1' },
      'frontend/radish.console': { version: '26.7.1' },
      'frontend/radish.ui': { version: '26.7.1' },
    },
  }));
  writeFixtureFile(rootDir, 'Directory.Build.props', `
<Version>26.7.1</Version>
<AssemblyVersion>26.7.1</AssemblyVersion>
<FileVersion>26.7.1</FileVersion>
`);
  writeFixtureFile(rootDir, 'lib/radish.lib/Cargo.toml', '[package]\nname = "radish-lib"\nversion = "26.7.1"\n');
  writeFixtureFile(rootDir, 'lib/radish.lib/Cargo.lock', '[[package]]\nname = "radish-lib"\nversion = "26.7.1"\n');
  writeFixtureFile(rootDir, 'clients/radish.flutter/pubspec.yaml', 'version: 26.7.1+1\n');

  return rootDir;
}

test('version sync updates only the local Rust package and rejects ambiguous lock entries', (t) => {
  const rootDir = createVersionFixture(t);
  const lock = 'lib/radish.lib/Cargo.lock';
  const external = '[[package]]\nname = "radish-lib"\nversion = "1.0.0"\nsource = "registry+https://example.org"\n\n';
  const local = '[[package]]\nname = "radish-lib"\nversion = "26.7.1"\ndependencies = [\n "example",\n]\n';
  writeFixtureFile(rootDir, lock, external + local.replace('26.7.1', '26.6.1'));
  assert.match(checkVersionContract({ rootDir }).issues.join('\n'), /Cargo\.lock#radish-lib.version/);
  syncVersionContract({ rootDir });
  assert.equal(fs.readFileSync(path.join(rootDir, lock), 'utf8'), external + local);
  assert.deepEqual(checkVersionContract({ rootDir }).issues, []);

  for (const invalid of [external, local + '\n' + local]) {
    writeFixtureFile(rootDir, lock, invalid);
    assert.match(checkVersionContract({ rootDir }).issues.join('\n'), /Cargo\.lock/);
    assert.throws(() => syncVersionContract({ rootDir }), /Cargo\.lock/);
    assert.equal(fs.readFileSync(path.join(rootDir, lock), 'utf8'), invalid);
  }
});

test('parseReleaseTag accepts product and hotfix track tags', () => {
  assert.deepEqual(parseReleaseTag('v26.7.1-test'), {
    productVersion: '26.7.1',
    hotfix: null,
    track: 'test',
  });
  assert.deepEqual(parseReleaseTag('v26.7.1.1203-release'), {
    productVersion: '26.7.1',
    hotfix: '1203',
    track: 'release',
  });
});

test('parseReleaseTag rejects malformed or unsupported tags', () => {
  assert.equal(parseReleaseTag('26.7.1-test'), null);
  assert.equal(parseReleaseTag('v26.07.1-test'), null);
  assert.equal(parseReleaseTag('v26.7.1.0001-test'), null);
  assert.equal(parseReleaseTag('v26.7.1-preview'), null);
});

test('parseReleaseRecordMetadata reads the machine-checkable release header', () => {
  const metadata = parseReleaseRecordMetadata(`---
releaseTag: v26.7.1-release
productVersion: 26.7.1
imageTag: v26.7.1-release
---
# Release
`);

  assert.deepEqual(metadata, {
    releaseTag: 'v26.7.1-release',
    productVersion: '26.7.1',
    imageTag: 'v26.7.1-release',
  });
});

test('checkVersionContract rejects manifest drift and obsolete workspace locks', (t) => {
  const rootDir = createVersionFixture(t);
  assert.deepEqual(checkVersionContract({ rootDir }).issues, []);

  writeFixtureFile(rootDir, 'frontend/radish.client/package.json', JSON.stringify({ version: '26.1.1' }));
  writeFixtureFile(rootDir, 'frontend/radish.client/package-lock.json', '{}');

  const issues = checkVersionContract({ rootDir }).issues;
  assert.ok(issues.some((issue) => issue.includes('frontend/radish.client/package.json#version')));
  assert.ok(issues.some((issue) => issue.includes('已废弃')));
});

test('checkVersionContract requires a matching record for release tags only', (t) => {
  const rootDir = createVersionFixture(t);
  assert.deepEqual(checkVersionContract({ rootDir, tag: 'v26.7.1-test' }).issues, []);
  assert.ok(checkVersionContract({ rootDir, tag: 'v26.7.1-release' }).issues.some(
    (issue) => issue.includes('发布记录'),
  ));

  writeFixtureFile(rootDir, 'docs/records/release-v26.7.1.md', `---
releaseTag: v26.7.1-release
productVersion: 26.7.1
imageTag: v26.7.1-release
---
# Release
`);
  assert.deepEqual(checkVersionContract({ rootDir, tag: 'v26.7.1-release' }).issues, []);
});
