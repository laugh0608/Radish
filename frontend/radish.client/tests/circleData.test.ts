import assert from 'node:assert/strict';
import test from 'node:test';
import { createCircleLoader, type CirclePage } from '../src/circle/circleData.ts';
import { buildCirclePath, parseCircleRoute, type CircleRoute } from '../src/circle/circleRouteState.ts';
import { createPublicRouteSourceState } from '../src/public/publicRouteNavigation.ts';

const feed = { tab: 'feed', page: 2 } as const;
const page = (total: number): CirclePage => ({ total, feedItems: [], userItems: [] });
const summary = (count: number) => ({ voFollowingCount: count, voFollowerCount: 5 });

function captureLoad() {
  const routes: CircleRoute[] = [];
  const pages: CirclePage[] = [];
  const summaries: number[] = [];
  const errors: unknown[] = [];
  const actions = {
    readSummary: async () => summary(3),
    replaceRoute: (route: CircleRoute) => routes.push(route),
    onPage: (value: CirclePage) => pages.push(value),
    onPageError: (error: unknown) => errors.push(error),
    onSummary: (value: ReturnType<typeof summary>) => summaries.push(value.voFollowingCount),
    onSummaryError: (error: unknown) => errors.push(error),
  };
  return { actions, routes, pages, summaries, errors };
}

for (const tab of ['feed', 'following', 'followers'] as const) {
  test(`圈子 ${tab} 从 11 条缩至 10 条时重读第一页，保留分区且不提交越界页`, async () => {
    const result = captureLoad();
    const requested: number[] = [];
    const last = page(10);
    await createCircleLoader().load({ tab, page: 2 }, {
      ...result.actions,
      readPage: async index => {
        requested.push(index);
        return index === 1 ? last : page(10);
      },
    });
    assert.deepEqual(requested, [2, 1]);
    assert.deepEqual(result.routes.map(buildCirclePath), [tab === 'feed' ? '/circle' : `/circle?tab=${tab}`]);
    assert.equal(result.pages.length, 1);
    assert.equal(result.pages[0], last);
    assert.deepEqual(result.summaries, [3]);
    assert.deepEqual(result.errors, []);
  });
}

test('总数为零时归第一页，无需补请求。合法页即使过滤后为空也不回退', async () => {
  for (const total of [0, 11]) {
    const result = captureLoad();
    const requested: number[] = [];
    await createCircleLoader().load({ tab: 'followers', page: 2 }, {
      ...result.actions,
      readPage: async index => { requested.push(index); return page(total); },
    });
    assert.deepEqual(requested, [2]);
    assert.deepEqual(result.routes, total ? [] : [{ tab: 'followers', page: 1 }]);
    assert.deepEqual(result.pages, [page(total)]);
  }
});

test('连续缩页按最新总数回退，详情来源只保留修正后的分区和页码', async () => {
  const result = captureLoad();
  const requested: number[] = [];
  const totals = [26, 19, 18];
  await createCircleLoader().load(parseCircleRoute('/circle', '?page=7')!, {
    ...result.actions,
    readPage: async index => { requested.push(index); return page(totals.shift()!); },
  });
  assert.deepEqual(requested, [7, 3, 2]);
  assert.deepEqual(result.routes.map(buildCirclePath), ['/circle?page=3', '/circle?page=2']);
  assert.deepEqual(result.pages, [page(18)]);
  const state = createPublicRouteSourceState({}, { app: 'circle', route: result.routes.at(-1)! },
    { app: 'forum', route: { kind: 'detail', postId: '123' } });
  assert.deepEqual(state.forumDetailSourceRoute, { app: 'circle', route: feed });
});

test('取消关注后补读失败保留修正页，重试成功，摘要失败不清空列表', async () => {
  const result = captureLoad();
  const loader = createCircleLoader();
  const failure = new Error('page');
  const unavailable = new Error('summary');
  await loader.load({ tab: 'following', page: 2 }, {
    ...result.actions,
    readPage: async index => {
      if (index === 1) throw failure;
      return page(10);
    },
  });
  assert.deepEqual(result.errors, [failure]);
  assert.deepEqual(result.pages, []);
  assert.deepEqual(result.routes, [{ tab: 'following', page: 1 }]);
  await loader.load(result.routes[0], {
    ...result.actions,
    readPage: async () => page(10),
    readSummary: async () => { throw unavailable; },
  });
  assert.deepEqual(result.pages, [page(10)]);
  assert.deepEqual(result.errors, [failure, unavailable]);
  assert.deepEqual(result.summaries, [3]);
});

test('同页屏蔽刷新后，旧列表和摘要晚到不能覆盖结果、改写 URL 或触发补读', async () => {
  const result = captureLoad();
  const loader = createCircleLoader();
  const oldPage = Promise.withResolvers<CirclePage>();
  const oldSummary = Promise.withResolvers<ReturnType<typeof summary>>();
  const requested: number[] = [];
  const first = loader.load(feed, {
    ...result.actions,
    readPage: index => { requested.push(index); return oldPage.promise; },
    readSummary: () => oldSummary.promise,
  });
  await loader.load(feed, { ...result.actions, readPage: async () => page(12) });
  oldPage.resolve(page(8));
  oldSummary.resolve(summary(42));
  await first;
  assert.deepEqual(requested, [2]);
  assert.deepEqual(result.routes, []);
  assert.deepEqual(result.pages, [page(12)]);
  assert.deepEqual(result.summaries, [3]);
});

test('切换分区后旧补读和旧摘要失败不能打断新请求，慢摘要也不阻塞列表', async () => {
  const result = captureLoad();
  const loader = createCircleLoader();
  const started = Promise.withResolvers<void>();
  const old = Promise.withResolvers<never>();
  const first = loader.load(feed, {
    ...result.actions,
    readPage: async index => {
      if (index === 2) return page(9);
      started.resolve();
      return old.promise;
    },
    readSummary: () => old.promise,
  });
  await started.promise;
  const latest = Promise.withResolvers<CirclePage>();
  const slowSummary = Promise.withResolvers<ReturnType<typeof summary>>();
  const second = loader.load({ tab: 'following', page: 1 }, {
    ...result.actions, readPage: () => latest.promise, readSummary: () => slowSummary.promise,
  });
  old.reject(new Error('expired'));
  await first;
  assert.deepEqual(result.errors, []);
  assert.deepEqual(result.pages, []);
  latest.resolve(page(5));
  await latest.promise;
  assert.deepEqual(result.pages, [page(5)]);
  assert.deepEqual(result.summaries, []);
  slowSummary.resolve(summary(5));
  await second;
  assert.deepEqual(result.summaries, [5]);
});

test('卸载或退出使在途响应失效，下一次加载可以继续', async () => {
  const loader = createCircleLoader();
  const result = captureLoad();
  const pending = loader.load(feed, { ...result.actions, readPage: async () => page(0) });
  loader.invalidate();
  await pending;
  assert.deepEqual([result.pages, result.summaries, result.routes, result.errors], [[], [], [], []]);
  await loader.load(feed, { ...result.actions, readPage: async () => page(11) });
  assert.deepEqual(result.pages, [page(11)]);
});
