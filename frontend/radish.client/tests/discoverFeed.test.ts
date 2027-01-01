import assert from 'node:assert/strict';
import test from 'node:test';
import type { PublicDiscoverFeedVo } from '@radish/http';
import { createDiscoverFeedLoader, type DiscoverFeedState } from '../src/public/discover/discoverFeed.ts';

function page(keys: string[], cursor: string | null, total = '31'): PublicDiscoverFeedVo {
  const end = '2026-12-23T12:00:00Z';
  return {
    voItems: keys.map(voKey => ({
      voKey, voKind: 4, voTitle: voKey, voSummary: '', voOccurredAtUtc: end,
      voTarget: { voKind: 3, voRequiresAuthentication: false },
    })),
    voPulse: {
      voWindowStartedAtUtc: '2026-12-22T12:00:00Z', voWindowEndedAtUtc: end,
      voDiscoverableChannelCount: '0', voEligibleItemCount: total, voKnowledgeContributionCount: '0',
    },
    voNextCursor: cursor,
    voHasMore: cursor !== null,
    voGeneratedAtUtc: end,
  };
}

function captureFeed() {
  const states: DiscoverFeedState[] = [];
  const requests: PromiseWithResolvers<PublicDiscoverFeedVo>[] = [];
  const cursors: (string | null)[] = [];
  const loader = createDiscoverFeedLoader(feed => {
    const request = Promise.withResolvers<PublicDiscoverFeedVo>();
    requests.push(request);
    cursors.push(feed?.voNextCursor ?? null);
    return request.promise;
  }, state => states.push(state));
  return { loader, requests, cursors, states, latest: () => states.at(-1)! };
}

for (const failure of [false, true]) {
  test(`旧续页${failure ? '失败' : '成功'}不能覆盖新首屏的列表、统计和游标，也不能提前结束新续页`, async () => {
    const { loader, requests, cursors, latest, states } = captureFeed();
    const first = loader.reload();
    requests[0].resolve(page(['30', '29'], 'old-28', '30'));
    await first;
    const stale = loader.loadMore();
    const refresh = loader.reload();
    assert.deepEqual(latest(), { status: 'loading', feed: null });
    const fresh = page(['31', '30'], 'new-29');
    requests[2].resolve(fresh);
    await refresh;
    const next = loader.loadMore();
    assert.deepEqual(latest(), { status: 'loading', feed: fresh });
    const count = states.length;
    if (failure) {
      requests[1].reject(new Error('previous page'));
    } else {
      requests[1].resolve(page(['28', '27'], 'old-26', '30'));
    }
    await stale;
    assert.equal(states.length, count);
    assert.deepEqual(cursors, [null, 'old-28', null, 'new-29']);
    requests[3].resolve(page(['29', '28'], 'new-27'));
    await next;
    assert.deepEqual(latest(), { status: 'ready', feed: page(['31', '30', '29', '28'], 'new-27') });
  });
}

test('重读首屏后忽略旧首屏，当前首屏失败时可从头重试', async () => {
  const { loader, requests, latest, cursors } = captureFeed();
  const stale = loader.reload();
  const active = loader.reload();
  const error = new Error('initial');
  requests[1].reject(error);
  await active;
  requests[0].resolve(page(['old'], 'old-next'));
  await stale;
  assert.deepEqual(latest(), { status: 'error', feed: null, error });
  loader.loadMore();
  const retry = loader.reload();
  requests[2].resolve(page([], null));
  await retry;
  assert.deepEqual(latest(), { status: 'ready', feed: page([], null) });
  assert.deepEqual(cursors, [null, null, null]);
});

test('续页失败保留原游标，重试时清除错误，重复点击只读一次，末页不再请求', async () => {
  const { loader, requests, latest, cursors } = captureFeed();
  const first = loader.reload();
  loader.loadMore();
  const feed = page(['3', '2'], 'next');
  requests[0].resolve(feed);
  await first;
  const more = loader.loadMore();
  loader.loadMore();
  const error = new Error('unavailable');
  requests[1].reject(error);
  await more;
  assert.deepEqual(latest(), { status: 'error', feed, error });
  const retry = loader.loadMore();
  assert.deepEqual(latest(), { status: 'loading', feed });
  requests[2].resolve(page(['2', '1', '1'], null));
  await retry;
  assert.deepEqual(latest(), { status: 'ready', feed: page(['3', '2', '1'], null) });
  assert.deepEqual(feed.voItems.map(item => item.voKey), ['3', '2']);
  loader.loadMore();
  assert.deepEqual(cursors, [null, 'next', 'next']);
});

test('续页数据无法合并时仍能从原游标重试', async () => {
  const { loader, requests, latest, cursors } = captureFeed();
  const first = loader.reload();
  const feed = page(['2'], 'last');
  requests[0].resolve(feed);
  await first;
  const more = loader.loadMore();
  requests[1].resolve({ ...page([], null), voItems: null } as unknown as PublicDiscoverFeedVo);
  await more;
  assert.equal(latest().status, 'error');
  assert.equal(latest().feed, feed);
  const retry = loader.loadMore();
  requests[2].resolve(page(['1'], null));
  await retry;
  assert.deepEqual(latest(), { status: 'ready', feed: page(['2', '1'], null) });
  assert.deepEqual(cursors, [null, 'last', 'last']);
});

test('切换语言或离开发现页后旧实例不能再发布状态，重新挂载可以加载首屏', async () => {
  const { loader, requests, states, latest } = captureFeed();
  const first = loader.reload();
  requests[0].resolve(page(['2'], 'last'));
  await first;
  const more = loader.loadMore();
  loader.invalidate();
  const count = states.length;
  requests[1].reject(new Error('unmounted'));
  await more;
  loader.loadMore();
  assert.equal(states.length, count);
  const fresh = loader.reload();
  requests[2].resolve(page(['new'], null));
  await fresh;
  assert.deepEqual(latest(), { status: 'ready', feed: page(['new'], null) });
});
