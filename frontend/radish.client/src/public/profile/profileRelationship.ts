import type { UserFollowStatus } from '@/api/userFollow';

type BlockAction = 'block' | 'unblock';
type StatusRequest = () => Promise<UserFollowStatus>;
type FailureKind = 'read' | 'follow' | 'block';

export interface ProfileRelationship {
  status: UserFollowStatus | null;
  loading: boolean;
  error: string | null;
  action: BlockAction | null;
  pending: boolean;
}

export const emptyRelationship: ProfileRelationship = {
  status: null, loading: false, error: null, action: null, pending: false,
};

// 其它冲突和网络错误仍可重试，不能从 HTTP 状态或提示文案推断互动权限。
export function isInteractionUnavailable(error: unknown): boolean {
  return error instanceof Error && 'code' in error && error.code === 'UserBlock.InteractionUnavailable';
}

// 读取、关注写入和屏蔽共享一个请求序号，不能各自用最后一次响应更新同一张名片。
export function createProfileRelationship(
  render: (value: ProfileRelationship) => void,
  report: (kind: FailureKind, message: string) => void,
  clearMessage: () => void,
) {
  let state = emptyRelationship;
  let read: StatusRequest | null = null;
  let revision = 0;
  let pendingFollow: number | null = null;
  let refreshPending = false;

  function update(change: Partial<ProfileRelationship>) {
    state = { ...state, ...change };
    render(state);
  }

  function fail(kind: FailureKind, error: unknown) {
    const message = error instanceof Error ? error.message : String(error);
    update({ loading: false, pending: false, error: message });
    report(kind, message);
  }

  function detach() {
    revision++;
    pendingFollow = null;
    read = null;
    refreshPending = false;
    state = emptyRelationship;
  }

  function attach(reader: StatusRequest | null) {
    detach();
    read = reader;
    return refresh();
  }

  async function refresh(blockError: string | null = null): Promise<void> {
    // 本地发布会同步通知订阅者。屏蔽完成时统一重读，避免和广播各读一次。
    if (state.pending) {
      refreshPending = true;
      return;
    }
    refreshPending = false;
    const request = ++revision;
    const followInFlight = pendingFollow !== null;
    clearMessage();
    update({ ...emptyRelationship, loading: Boolean(read) });
    if (!read) return;
    try {
      const status = await read();
      if (request !== revision) return;
      if (status.voInteractionUnavailable) {
        pendingFollow = null;
      } else if (followInFlight && pendingFollow === null) {
        // 读取期间关注写入已结束，只有仍可互动时才需要核对最新计数。
        return refresh(blockError);
      }
      update({ status, loading: pendingFollow !== null, error: blockError });
    } catch (error) {
      if (request === revision) fail('read', error);
    }
  }

  async function toggleFollow(write: StatusRequest, onSuccess: () => void) {
    if (!state.status?.voCanFollow || state.loading || state.pending || state.action) return;
    const request = ++revision;
    pendingFollow = request;
    update({ loading: true, error: null });
    let status: UserFollowStatus;
    try {
      status = await write();
    } catch (error) {
      if (request !== revision) return;
      if (isInteractionUnavailable(error)) {
        // 写入已被明确拒绝，不让 finally 把这次重读当成写入期间的外部刷新。
        pendingFollow = null;
        await refresh();
      } else {
        fail('follow', error);
      }
      return;
    } finally {
      if (pendingFollow === request) {
        pendingFollow = null;
        // 重读先完成且仍可互动时补读。正在重读或重读失败时没有可用快照。
        if (request !== revision && state.status && !state.pending) await refresh(state.error);
      }
    }
    if (request !== revision) return;
    update({ status, loading: false });
    onSuccess();
  }

  function select(action: BlockAction | null) {
    if (state.pending) return;
    if (action === 'block' && (!state.status || state.status.voInteractionUnavailable)) return;
    if (action === 'unblock' && !state.status?.voIsBlockedByCurrentUser) return;
    update({ action, error: null });
  }

  async function confirm(write: (action: BlockAction) => Promise<void>) {
    const { action } = state;
    if (!action || state.pending) return;
    const request = ++revision;
    refreshPending = pendingFollow !== null;
    clearMessage();
    update({ pending: true, loading: false, error: null });
    try {
      await write(action);
    } catch (error) {
      if (request !== revision) return;
      fail('block', error);
      if (refreshPending) await refresh(state.error);
      return;
    }
    if (request !== revision) return;
    // 屏蔽回执没有关注者总数。也不能在并发关注或外部变更后沿用旧快照。
    pendingFollow = null;
    update({ pending: false });
    await refresh();
  }

  return { attach, detach, refresh, toggleFollow, select, confirm };
}
