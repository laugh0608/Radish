import assert from 'node:assert/strict';
import test from 'node:test';
import {
  createProfileRelationship, emptyRelationship, isInteractionUnavailable, type ProfileRelationship,
} from '../src/public/profile/profileRelationship.ts';
import type { UserFollowStatus } from '../src/api/userFollow.ts';

function denied() {
  return Object.assign(new Error('当前无法与该用户互动'), {
    name: 'ApiResponseError', httpStatus: 409, code: 'UserBlock.InteractionUnavailable',
  });
}

test('互动拒绝按业务码识别，其他冲突、网络失败和相同提示均不改变权限', () => {
  assert.equal(isInteractionUnavailable(denied()), true);
  for (const error of [
    Object.assign(denied(), { code: 'UserBlock.RelationshipTemporarilyUnavailable' }),
    Object.assign(new Error('当前无法与该用户互动'), { httpStatus: 409 }),
    new TypeError('Failed to fetch'), new Error('UserBlock.InteractionUnavailable'), null,
  ]) {
    assert.equal(isInteractionUnavailable(error), false);
  }
});

function status(following = false, blocked = false): UserFollowStatus {
  return {
    voTargetUserId: '1002', voIsFollowing: following, voIsFollower: false,
    voFollowerCount: following ? 11 : 10, voFollowingCount: 3,
    voCanFollow: !blocked, voCanDirectMessage: !blocked, voCanInteract: !blocked,
    voInteractionUnavailable: blocked, voIsBlockedByCurrentUser: blocked,
  };
}

function setup(clearMessage = () => {}) {
  const renders: ProfileRelationship[] = [];
  const errors: string[] = [];
  const requests = createProfileRelationship(s => renders.push(s), (_, message) => errors.push(message), clearMessage);
  return { requests, renders, errors, state: () => renders.at(-1)! };
}

for (const following of [false, true]) {
  test(`${following ? '取消关注' : '关注'}被拒时立即清空权限、计数和私聊，重读后不猜测屏蔽方向`, async () => {
    let messageActive = false;
    const { requests, state, errors } = setup(() => { messageActive = false; });
    const reread = Promise.withResolvers<UserFollowStatus>();
    let reads = 0;
    let writes = 0;
    await requests.attach(async () => ++reads === 1 ? status(following) : reread.promise);
    messageActive = true;
    const pending = requests.toggleFollow(async () => { writes++; throw denied(); }, () => assert.fail('拒绝后跳转'));
    await Promise.resolve();
    assert.deepEqual(state(), { ...emptyRelationship, loading: true });
    assert.equal(messageActive, false);
    requests.select('block');
    assert.equal(state().action, null);
    await requests.toggleFollow(async () => { writes++; return status(true); }, () => {});
    const current = { ...status(false, true), voIsBlockedByCurrentUser: false, voFollowerCount: 7 };
    reread.resolve(current);
    await pending;
    assert.deepEqual(state(), { ...emptyRelationship, status: current });
    assert.equal(writes, 1);
    assert.equal(reads, 2);
    assert.deepEqual(errors, []);
  });
}

test('互动拒绝后重读失败只允许手动重读，不自动补读或重放写入', async () => {
  const { requests, state, errors } = setup();
  let reads = 0;
  let writes = 0;
  await requests.attach(async () => {
    if (++reads === 2) throw new Error('重读失败');
    return status();
  });
  const write = async () => { writes++; throw denied(); };
  await requests.toggleFollow(write, () => {});
  assert.deepEqual(state(), { ...emptyRelationship, error: '重读失败' });
  assert.deepEqual(errors, ['重读失败']);
  assert.equal(reads, 2);
  await requests.toggleFollow(write, () => {});
  await requests.refresh();
  assert.equal(reads, 3);
  assert.equal(writes, 1);
  assert.deepEqual(state(), { ...emptyRelationship, status: status() });
});

test('拒绝后服务端已允许互动时只读一次，清除打开的旧屏蔽确认框', async () => {
  const { requests, state } = setup();
  let reads = 0;
  await requests.attach(async () => ({ ...status(), voFollowerCount: ++reads }));
  const pending = requests.toggleFollow(async () => { throw denied(); }, () => {});
  requests.select('block');
  await pending;
  assert.equal(reads, 2);
  assert.deepEqual(state(), { ...emptyRelationship, status: { ...status(), voFollowerCount: 2 } });
});

test('切换主页后迟到的互动拒绝不打断新主页的私聊或重读新关系', async () => {
  let clears = 0;
  const { requests, state, errors } = setup(() => { clears++; });
  await requests.attach(async () => status());
  const write = Promise.withResolvers<UserFollowStatus>();
  const pending = requests.toggleFollow(() => write.promise, () => {});
  let reads = 0;
  const next = { ...status(true), voTargetUserId: '1003' };
  await requests.attach(async () => { reads++; return next; });
  const before = clears;
  write.reject(denied());
  await pending;
  assert.deepEqual(state().status, next);
  assert.equal(reads, 1);
  assert.equal(clears, before);
  assert.deepEqual(errors, []);
});

for (const result of ['仍不可互动', '重读失败', '已可互动']) {
  test(`私聊被拒触发重读，关注回执先到时等待重读结果再决定是否补读：${result}`, async () => {
    const { requests, state } = setup();
    const write = Promise.withResolvers<UserFollowStatus>();
    const read = Promise.withResolvers<UserFollowStatus>();
    let reads = 0;
    await requests.attach(async () => {
      if (++reads === 1) return status();
      if (reads === 2) return read.promise;
      return status(true);
    });
    const follow = requests.toggleFollow(() => write.promise, () => assert.fail('旧关注触发跳转'));
    const refresh = requests.refresh();
    write.resolve(status(true));
    await follow;
    assert.equal(reads, 2);
    assert.deepEqual(state(), { ...emptyRelationship, loading: true });
    if (result === '重读失败') read.reject(new Error('读取失败'));
    else read.resolve(status(false, result === '仍不可互动'));
    await refresh;
    assert.equal(reads, result === '已可互动' ? 3 : 2);
    if (result === '重读失败') assert.deepEqual(state(), { ...emptyRelationship, error: '读取失败' });
    else assert.deepEqual(state().status, result === '已可互动' ? status(true) : status(false, true));
  });
}

test('私聊被拒且重读失败后，迟到的关注成功不自动重试或覆盖错误', async () => {
  const { requests, state } = setup();
  const write = Promise.withResolvers<UserFollowStatus>();
  let reads = 0;
  await requests.attach(async () => {
    if (++reads === 2) throw new Error('读取失败');
    return status();
  });
  const follow = requests.toggleFollow(() => write.promise, () => assert.fail('旧关注触发跳转'));
  await requests.refresh();
  write.resolve(status(true));
  await follow;
  assert.equal(reads, 2);
  assert.deepEqual(state(), { ...emptyRelationship, error: '读取失败' });
});

for (const following of [false, true]) {
  for (const failed of [false, true]) {
    test(`屏蔽后忽略迟到的${following ? '取消关注' : '关注'}${failed ? '失败' : '成功'}，不回写权限、计数、错误或导航`, async () => {
      const { requests, renders, errors, state } = setup();
      const write = Promise.withResolvers<UserFollowStatus>();
      let server = status(following);
      let reads = 0;
      await requests.attach(async () => { reads++; return server; });
      const pending = requests.toggleFollow(() => write.promise, () => assert.fail('旧请求触发导航'));
      requests.select('block');
      await requests.confirm(async action => {
        assert.equal(action, 'block');
        server = status(false, true);
        await requests.refresh(); // 本地同步广播
      });
      assert.deepEqual(state(), { ...emptyRelationship, status: server });
      const count = renders.length;
      if (failed) write.reject(new Error('过期错误'));
      else write.resolve(status(!following));
      await pending;
      assert.equal(renders.length, count);
      assert.deepEqual(errors, []);
      assert.equal(reads, 2);
    });
  }
}

test('普通关注失败后可重试，重复点击不重复写入，只有当前成功操作执行导航', async () => {
  const { requests, state } = setup();
  await requests.attach(async () => status());
  let navigations = 0;
  const done = () => { navigations++; };
  await requests.toggleFollow(async () => { throw new Error('失败'); }, done);
  assert.equal(state().error, '失败');
  assert.equal(state().loading, false);
  const first = requests.toggleFollow(async () => status(true), done);
  await requests.toggleFollow(async () => assert.fail('重复关注'), done);
  await first;
  assert.equal(navigations, 1);
  assert.deepEqual(state(), { ...emptyRelationship, status: status(true) });
});

test('屏蔽在途合并刷新并阻止重复提交，解除后采用新快照且不恢复关注', async () => {
  const { requests, state } = setup();
  let server = status(true);
  let reads = 0;
  await requests.attach(async () => { reads++; return server; });
  requests.select('block');
  const block = Promise.withResolvers<void>();
  const pending = requests.confirm(() => block.promise);
  await requests.refresh();
  await requests.confirm(async () => assert.fail('重复屏蔽'));
  await requests.toggleFollow(async () => assert.fail('屏蔽中不可关注'), () => {});
  assert.equal(state().pending, true);
  assert.equal(reads, 1);
  server = status(false, true);
  block.resolve();
  await pending;
  assert.equal(reads, 2);
  requests.select('unblock');
  await requests.confirm(async action => {
    assert.equal(action, 'unblock');
    server = { ...status(), voFollowerCount: 22 };
  });
  assert.deepEqual(state(), { ...emptyRelationship, status: server });
});

test('写入成功、状态重读失败时清空旧权限和计数，重试只读不写', async () => {
  const { requests, state } = setup();
  let writes = 0;
  let reads = 0;
  await requests.attach(async () => {
    if (++reads === 2) throw new Error('读取失败');
    return reads === 1 ? status(true) : status(false, true);
  });
  requests.select('block');
  await requests.confirm(async () => { writes++; });
  assert.deepEqual(state(), { ...emptyRelationship, error: '读取失败' });
  requests.select('block');
  await requests.confirm(async () => { writes++; });
  await requests.refresh();
  assert.equal(writes, 1);
  assert.deepEqual(state().status, status(false, true));
});

test('屏蔽写入失败保留确认与错误，再次确认可成功', async () => {
  const { requests, state } = setup();
  let server = status();
  await requests.attach(async () => server);
  requests.select('block');
  await requests.confirm(async () => { throw new Error('屏蔽失败'); });
  assert.deepEqual(state(), { ...emptyRelationship, status: server, action: 'block', error: '屏蔽失败' });
  await requests.confirm(async () => { server = status(false, true); });
  assert.deepEqual(state(), { ...emptyRelationship, status: server });
});

for (const interruptedBy of ['关系广播', '屏蔽失败']) {
  test(`${interruptedBy}后的首次重读可能早于关注入库，写完补读且不吞掉屏蔽错误`, async () => {
    const { requests, state } = setup();
    const write = Promise.withResolvers<UserFollowStatus>();
    let server = status();
    await requests.attach(async () => server);
    const pending = requests.toggleFollow(() => write.promise, () => assert.fail('过期导航'));
    if (interruptedBy === '关系广播') await requests.refresh();
    else {
      requests.select('block');
      await requests.confirm(async () => { throw new Error('屏蔽失败'); });
    }
    assert.equal(state().loading, true);
    server = { ...status(true), voFollowerCount: 15 };
    write.resolve(status(true));
    await pending;
    assert.deepEqual(state().status, server);
    assert.equal(state().error, interruptedBy === '关系广播' ? null : '屏蔽失败');
    assert.equal(state().loading, false);
  });
}

test('前一次读取成功或失败都不能结束新加载，切换目标、换号再返回也隔离旧写入', async () => {
  const { requests, state, renders, errors } = setup();
  const first = Promise.withResolvers<UserFollowStatus>();
  const second = Promise.withResolvers<UserFollowStatus>();
  const third = Promise.withResolvers<UserFollowStatus>();
  const reads = [first, second, third];
  const initial = requests.attach(() => reads.shift()!.promise);
  const retry = requests.refresh();
  const latest = requests.refresh();
  second.reject(new Error('旧错误'));
  first.resolve(status(true));
  await Promise.all([initial, retry]);
  assert.deepEqual(state(), { ...emptyRelationship, loading: true });
  third.resolve(status());
  await latest;
  const follow = Promise.withResolvers<UserFollowStatus>();
  const block = Promise.withResolvers<void>();
  const pending = requests.toggleFollow(() => follow.promise, () => assert.fail('旧导航'));
  requests.select('block');
  const confirming = requests.confirm(() => block.promise);
  await requests.attach(null);
  await requests.attach(async () => status(false, true));
  const count = renders.length;
  follow.resolve(status(true));
  block.reject(new Error('旧屏蔽失败'));
  await Promise.all([pending, confirming]);
  assert.equal(renders.length, count);
  assert.deepEqual(errors, []);
  assert.deepEqual(state().status, status(false, true));
});

test('卸载后旧屏蔽成功允许完成原操作清理，但不会再渲染或发起读取', async () => {
  const { requests, renders } = setup();
  let reads = 0;
  await requests.attach(async () => { reads++; return status(); });
  const write = Promise.withResolvers<void>();
  let completed = false;
  requests.select('block');
  const pending = requests.confirm(async () => { await write.promise; completed = true; });
  requests.detach();
  const count = renders.length;
  write.resolve();
  await pending;
  assert.equal(completed, true);
  assert.equal(reads, 1);
  assert.equal(renders.length, count);
});
