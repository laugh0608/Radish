import type { UserFollowSummary, UserFollowUser } from '@/api/userFollow';
import type { PostItem } from '@/types/forum';
import { resolveCirclePage, type CircleRoute } from './circleRouteState.ts';

export interface CirclePage {
  total: number;
  feedItems: PostItem[];
  userItems: UserFollowUser[];
}

interface CircleLoadActions {
  readPage: (page: number) => Promise<CirclePage>;
  readSummary: () => Promise<UserFollowSummary>;
  replaceRoute: (route: CircleRoute) => void;
  onPage: (page: CirclePage) => void;
  onPageError: (error: unknown) => void;
  onSummary: (summary: UserFollowSummary) => void;
  onSummaryError: (error: unknown) => void;
}

export function createCircleLoader() {
  let generation = 0;

  function invalidate() {
    generation += 1;
  }

  async function load(route: CircleRoute, actions: CircleLoadActions) {
    const request = ++generation;
    const isCurrent = () => request === generation;

    async function loadPage() {
      let current = route;
      while (isCurrent()) {
        const result = await actions.readPage(current.page);
        if (!isCurrent()) {
          return;
        }

        // 关系分页后还会过滤停用用户，仅按总数判断越界。连续缩页时只向前纠正。
        const resolved = resolveCirclePage(current, result.total);
        if (resolved.page !== current.page) {
          actions.replaceRoute(resolved);
          if (result.total > 0) {
            current = resolved;
            continue;
          }
        }
        actions.onPage(result);
        return;
      }
    }

    // 摘要与列表各自完成，慢摘要不阻塞正文。旧请求也不能改写错误或结束新请求的加载态。
    async function loadSummary() {
      try {
        const summary = await actions.readSummary();
        if (isCurrent()) {
          actions.onSummary(summary);
        }
      } catch (error) {
        if (isCurrent()) {
          actions.onSummaryError(error);
        }
      }
    }

    await Promise.all([
      loadSummary(),
      loadPage().catch(error => {
        if (isCurrent()) {
          actions.onPageError(error);
        }
      }),
    ]);
  }

  return { load, invalidate };
}
