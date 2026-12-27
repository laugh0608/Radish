import assert from 'node:assert/strict';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import { rolldown } from 'rolldown';

// 使用实际同步模块，把账号和浏览器存储替换为本测试独有的对象。
const source = fileURLToPath(new URL('../src/services/userInteractionSync.ts', import.meta.url));
const bundle = await rolldown({
  input: source,
  plugins: [{
    name: 'interaction-sync-fixture',
    resolveId(id) {
      if (id === '@/stores/userStore' || id === '@/utils/logger') return '\0' + id;
    },
    load(id) {
      if (id === '\0@/stores/userStore') return 'export const useUserStore = { getState: () => window.viewer };';
      if (id === '\0@/utils/logger') return 'export const log = { warn() {} };';
    },
  }],
});
const { output } = await bundle.generate({ format: 'esm' });
await bundle.close();

async function fixture() {
  const storage = new Map<string, string>();
  const events: string[] = [];
  const viewer = { userId: '42' };
  let receive: (event: { key: string; newValue: string }) => void;
  const window = {
    viewer,
    addEventListener(name: string, callback: typeof receive) {
      if (name === 'storage') receive = callback;
    },
    localStorage: {
      getItem: (key: string) => storage.get(key) ?? null,
      removeItem: (key: string) => storage.delete(key),
      setItem(key: string, value: string) {
        if (key === 'radish:user-interaction:revision' && value !== storage.get(key)) events.push(value);
        storage.set(key, value);
      },
    },
  };
  const code = 'export let window; export function mount(mock) { window = mock; }\n' + output[0].code;
  const sync = await import(`data:text/javascript;base64,${Buffer.from(code).toString('base64')}#${crypto.randomUUID()}`);
  sync.mount(window);
  const notify = (accountKey: string, relationshipVersion: string) => receive({
    key: 'radish:user-interaction:revision', newValue: JSON.stringify({ accountKey, relationshipVersion }),
  });
  return { sync, viewer, events, notify };
}

test('不同屏蔽关系可同版本或低版本，跨标签、实时及本地通知均失效，忽略其他账号及非法版本', async () => {
  const { sync, events, notify } = await fixture();
  const versions: string[] = [];
  const stop = sync.subscribeUserInteractionChanged(({ voRelationshipVersion }) => versions.push(voRelationshipVersion));
  sync.handleRealtimeUserInteractionChanged({ voRelationshipVersion: '12' });
  notify('42', '1');
  notify('42', '1');
  notify('43', '2');
  notify('42', 'invalid');
  sync.publishUserInteractionChanged({ voRelationshipVersion: '1' });
  sync.publishUserInteractionChanged({ voRelationshipVersion: '1' });
  stop();
  notify('42', '3');
  assert.deepEqual(versions, ['12', '1', '1', '1', '1']);
  assert.equal(events.length, 2);
  for (const event of events) assert.deepEqual(JSON.parse(event), { accountKey: '42', relationshipVersion: '1' });
});

test('换号后的成功回执仅清理原账号的原操作键，迟到的重复回执保留新键', async () => {
  const { sync, viewer } = await fixture();
  const key = () => sync.getStableUserInteractionOperationKey('block', 'target');
  const operationKey = key();
  assert.equal(key(), operationKey);
  viewer.userId = '43';
  const other = key();
  const finish = () => sync.completeUserInteractionOperation('block', 'target', { accountKey: '42', operationKey });
  finish();
  assert.equal(key(), other);
  viewer.userId = '42';
  const next = key();
  assert.notEqual(next, operationKey);
  finish();
  assert.equal(key(), next);
});
