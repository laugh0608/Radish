import type { PublicDiscoverFeedVo } from '@radish/http';

export type DiscoverFeedState =
  | { status: 'loading'; feed: PublicDiscoverFeedVo | null }
  | { status: 'ready'; feed: PublicDiscoverFeedVo }
  | { status: 'error'; feed: PublicDiscoverFeedVo | null; error: unknown };

function appendPage(feed: PublicDiscoverFeedVo, page: PublicDiscoverFeedVo): PublicDiscoverFeedVo {
  const knownKeys = new Set(feed.voItems.map(item => item.voKey));
  const items = [...feed.voItems];
  for (const item of page.voItems) {
    if (!knownKeys.has(item.voKey)) {
      knownKeys.add(item.voKey);
      items.push(item);
    }
  }
  return { ...page, voItems: items };
}

export function createDiscoverFeedLoader(
  readPage: (feed: PublicDiscoverFeedVo | null) => Promise<PublicDiscoverFeedVo>,
  publish: (state: DiscoverFeedState) => void,
) {
  let current: DiscoverFeedState | null = null;

  function update(state: DiscoverFeedState) {
    current = state;
    publish(state);
  }

  async function load(feed: PublicDiscoverFeedVo | null) {
    // 每次请求独占一个加载状态。重读首屏或卸载后，旧请求不能再提交结果或结束新请求。
    const request = { status: 'loading', feed } as const;
    update(request);
    let next: DiscoverFeedState;
    try {
      const page = await readPage(feed);
      if (current !== request) {
        return;
      }
      next = { status: 'ready', feed: feed ? appendPage(feed, page) : page };
    } catch (error) {
      next = { status: 'error', feed, error };
    }
    if (current === request) {
      update(next);
    }
  }

  function loadMore() {
    if (current?.status === 'loading' || !current?.feed?.voHasMore || !current.feed.voNextCursor) {
      return;
    }
    return load(current.feed);
  }

  return {
    reload: () => load(null),
    loadMore,
    invalidate: () => { current = null; },
  };
}
