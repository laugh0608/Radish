import assert from 'node:assert/strict';
import test from 'node:test';
import { circleUserEmptyKeys, formatCircleDateTime, formatCircleNumber } from '../src/circle/circlePresentation.ts';
import { enCommunity } from '../src/locales/en/community.ts';
import { zhCommunity } from '../src/locales/zh/community.ts';

test('关系列表总数为零时保留关注与粉丝各自的空态', () => {
  assert.deepEqual(circleUserEmptyKeys('following', 0), {
    title: 'circle.empty.followingTitle', description: 'circle.followingEmpty',
  });
  assert.deepEqual(circleUserEmptyKeys('followers', 0), {
    title: 'circle.empty.followersTitle', description: 'circle.followersEmpty',
  });
});

for (const tab of ['following', 'followers'] as const) {
  test(`圈子 ${tab} 仅有一页或跨页时，过滤后的空页只说明本页无可见用户`, () => {
    for (const total of [1, 10, 11]) {
      const empty = circleUserEmptyKeys(tab, total);
      assert.equal(zhCommunity[empty.title], '本页暂无可见用户');
      assert.equal(enCommunity[empty.title], 'No users to show on this page');
      assert.match(zhCommunity[empty.description], /总数包含/);
      assert.match(enCommunity[empty.description], /total includes/);
    }
  });
}

test('圈子数字展示应跟随当前语言区域', () => {
  assert.equal(formatCircleNumber(12345, 'zh'), '12,345');
  assert.equal(formatCircleNumber(12345, 'en'), '12,345');
});

test('圈子日期展示应跟随当前语言区域并保留时区', () => {
  const value = '2026-07-15T04:30:00Z';

  assert.equal(formatCircleDateTime(value, 'Asia/Shanghai', 'zh'), '2026-07-15 12:30:00');
  assert.match(formatCircleDateTime(value, 'Asia/Shanghai', 'en'), /07\/15\/2026, 12:30:00/);
  assert.equal(formatCircleDateTime('invalid', 'Asia/Shanghai', 'en', 'Unknown'), 'Unknown');
});
