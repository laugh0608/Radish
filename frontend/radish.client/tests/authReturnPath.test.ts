import assert from 'node:assert/strict';
import test from 'node:test';
import {
  buildCircleReturnPath,
  buildCurrentDesktopReturnPath,
  buildDesktopForumPostReturnPath,
  buildDesktopForumReturnPath,
  buildDesktopShopOrderReturnPath,
  buildDesktopShopPrivateViewReturnPath,
  buildDesktopShopProductReturnPath,
  buildDocsAuthorComposeReturnPath,
  buildDocsAuthorEditReturnPath,
  buildDocsAuthorMineReturnPath,
  buildDocsAuthorRevisionsReturnPath,
  buildMeAttachmentsReturnPath,
  buildMeAssetTransactionsReturnPath,
  buildMeAssetsReturnPath,
  buildMeContentReturnPath,
  buildMeExperienceReturnPath,
  buildMeHistoryReturnPath,
  buildMeAppealsReturnPath,
  buildMeBlockedReturnPath,
  buildMeReportsReturnPath,
  buildMeReturnPath,
  buildMessagesReturnPath,
  buildNotificationsReturnPath,
  buildPetReturnPath,
  buildPublicForumComposeReturnPath,
  buildPublicForumPostReturnPath,
  buildPublicProfileFollowReturnPath,
  buildPublicProfileMessageReturnPath,
  buildShopInventoryReturnPath,
  buildShopOrderReturnPath,
  buildShopOrdersReturnPath,
  buildShopProductPurchaseReturnPath,
  buildShopProductReviewReturnPath,
  consumeAuthReturnPath,
  normalizeAuthReturnPath,
  rememberAuthReturnPath,
} from '../src/services/authReturnPath.ts';

class MemoryStorage implements Storage {
  private readonly values = new Map<string, string>();

  get length(): number {
    return this.values.size;
  }

  clear(): void {
    this.values.clear();
  }

  getItem(key: string): string | null {
    return this.values.get(key) ?? null;
  }

  key(index: number): string | null {
    return Array.from(this.values.keys())[index] ?? null;
  }

  removeItem(key: string): void {
    this.values.delete(key);
  }

  setItem(key: string, value: string): void {
    this.values.set(key, value);
  }
}

test('normalizeAuthReturnPath 只接受受控私域入口、正式 Web 交易回流、desktop 深链和公开论坛受控意图', () => {
  assert.equal(normalizeAuthReturnPath('/desktop?app=shop&productId=2042219067430928384'), '/desktop?app=shop&productId=2042219067430928384');
  assert.equal(normalizeAuthReturnPath('/desktop?app=forum&postId=2042219067430928384'), '/desktop?app=forum&postId=2042219067430928384');
  assert.equal(normalizeAuthReturnPath('/desktop/?app=shop&view=orders'), '/desktop/?app=shop&view=orders');
  assert.equal(normalizeAuthReturnPath('/circle'), '/circle');
  assert.equal(normalizeAuthReturnPath('/circle/?tab=following&page=2'), '/circle?tab=following&page=2');
  assert.equal(normalizeAuthReturnPath('/circle?tab=feed&page=1'), '/circle');
  assert.equal(normalizeAuthReturnPath('/notifications'), '/notifications');
  assert.equal(normalizeAuthReturnPath('/notifications/'), '/notifications');
  assert.equal(normalizeAuthReturnPath('/messages'), '/messages');
  assert.equal(
    normalizeAuthReturnPath('/messages/?channelId=2042219067430928390&messageId=2042219067430928391'),
    '/messages?channelId=2042219067430928390&messageId=2042219067430928391',
  );
  assert.equal(normalizeAuthReturnPath('/me'), '/me');
  assert.equal(normalizeAuthReturnPath('/me/'), '/me');
  assert.equal(normalizeAuthReturnPath('/me/assets'), '/me/assets');
  assert.equal(normalizeAuthReturnPath('/me/assets/transactions'), '/me/assets/transactions');
  assert.equal(normalizeAuthReturnPath('/me/content'), '/me/content');
  assert.equal(normalizeAuthReturnPath('/me/content?tab=comments&page=2'), '/me/content?tab=comments&page=2');
  assert.equal(normalizeAuthReturnPath('/me/content?tab=bookmarks&page=2'), '/me/content?tab=bookmarks&page=2');
  assert.equal(normalizeAuthReturnPath('/me/content?tab=posts&page=1'), '/me/content');
  assert.equal(normalizeAuthReturnPath('/me/history?page=3'), '/me/history?page=3');
  assert.equal(
    normalizeAuthReturnPath('/me/attachments?businessType=Post&keyword=cover&page=2'),
    '/me/attachments?businessType=Post&keyword=cover&page=2',
  );
  assert.equal(normalizeAuthReturnPath('/me/experience?page=4'), '/me/experience?page=4');
  assert.equal(normalizeAuthReturnPath('/me/reports?page=2'), '/me/reports?page=2');
  assert.equal(normalizeAuthReturnPath('/me/appeals?case=case_public&page=2'), '/me/appeals?page=2&case=case_public');
  assert.equal(normalizeAuthReturnPath('/me/appeals?appeal=appeal_public'), '/me/appeals?appeal=appeal_public');
  assert.equal(normalizeAuthReturnPath('/me/blocked?page=3'), '/me/blocked?page=3');
  assert.equal(normalizeAuthReturnPath('/pet'), '/pet');
  assert.equal(normalizeAuthReturnPath('/pet/'), '/pet');
  assert.equal(normalizeAuthReturnPath('/farm/'), '/farm');
  assert.equal(
    normalizeAuthReturnPath('/shop/product/2042219067430928384?intent=purchase'),
    '/shop/product/2042219067430928384?intent=purchase',
  );
  assert.equal(
    normalizeAuthReturnPath('/shop/product/2042219067430928384?intent=review'),
    '/shop/product/2042219067430928384?intent=review',
  );
  assert.equal(normalizeAuthReturnPath('/shop/orders'), '/shop/orders');
  assert.equal(normalizeAuthReturnPath('/shop/order/2042219067430928385'), '/shop/order/2042219067430928385');
  assert.equal(normalizeAuthReturnPath('/shop/inventory'), '/shop/inventory');
  assert.equal(
    normalizeAuthReturnPath('/forum/post/PST_018F6B6F7C7D70008F8F8F8F8F8F8F8F?intent=comment'),
    '/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=comment',
  );
  assert.equal(
    normalizeAuthReturnPath('/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=quickReply&commentId=2042219067430928385'),
    '/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?commentId=2042219067430928385&intent=quickReply',
  );
  assert.equal(
    normalizeAuthReturnPath('/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=answer'),
    '/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=answer',
  );
  assert.equal(
    normalizeAuthReturnPath('/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=edit'),
    '/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=edit',
  );
  assert.equal(
    normalizeAuthReturnPath('/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=history'),
    '/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=history',
  );
  assert.equal(
    normalizeAuthReturnPath('/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=reward'),
    '/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=reward',
  );
  assert.equal(
    normalizeAuthReturnPath('/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=bookmark'),
    '/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=bookmark',
  );
  assert.equal(
    normalizeAuthReturnPath('/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=reward&commentId=2042219067430928385'),
    '/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?commentId=2042219067430928385&intent=reward',
  );
  assert.equal(normalizeAuthReturnPath('/forum/compose'), '/forum/compose');
  assert.equal(normalizeAuthReturnPath('/forum/compose?category=2042219067430928384'), '/forum/compose?category=2042219067430928384');
  assert.equal(normalizeAuthReturnPath('/docs/mine'), '/docs/mine');
  assert.equal(normalizeAuthReturnPath('/docs/mine/'), '/docs/mine');
  assert.equal(normalizeAuthReturnPath('/docs/compose'), '/docs/compose');
  assert.equal(normalizeAuthReturnPath('/docs/edit/2042219067430928384'), '/docs/edit/2042219067430928384');
  assert.equal(normalizeAuthReturnPath('/docs/revisions/2042219067430928384'), '/docs/revisions/2042219067430928384');
  assert.equal(
    normalizeAuthReturnPath('/u/USR_018F6B6F7C7D70008F8F8F8F8F8F8F8F?intent=follow'),
    '/u/usr_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=follow',
  );
  assert.equal(
    normalizeAuthReturnPath('/u/USR_018F6B6F7C7D70008F8F8F8F8F8F8F8F?intent=message'),
    '/u/usr_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=message',
  );
  assert.equal(normalizeAuthReturnPath('/circle?tab=hot'), null);
  assert.equal(normalizeAuthReturnPath('/circle?tab=following&tab=followers'), null);
  assert.equal(normalizeAuthReturnPath('/circle?page=2&page=3'), null);
  assert.equal(normalizeAuthReturnPath('/circle?from=discover'), null);
  assert.equal(normalizeAuthReturnPath('/circle#feed'), null);
  assert.equal(normalizeAuthReturnPath('/notifications?filter=unread'), null);
  assert.equal(normalizeAuthReturnPath('/notifications#unread'), null);
  assert.equal(normalizeAuthReturnPath('/messages?messageId=2042219067430928391'), null);
  assert.equal(normalizeAuthReturnPath('/messages?channelId=0'), null);
  assert.equal(normalizeAuthReturnPath('/messages?channelId=2042219067430928390&messageId=abc'), null);
  assert.equal(normalizeAuthReturnPath('/messages?channelId=2042219067430928390&from=notification'), null);
  assert.equal(normalizeAuthReturnPath('/me?tab=assets'), null);
  assert.equal(normalizeAuthReturnPath('/me#growth'), null);
  assert.equal(normalizeAuthReturnPath('/me/assets?tab=history'), null);
  assert.equal(normalizeAuthReturnPath('/me/assets/transactions#latest'), null);
  assert.equal(normalizeAuthReturnPath('/me/content?tab=likes'), null);
  assert.equal(normalizeAuthReturnPath('/me/content?tab=comments&tab=posts'), null);
  assert.equal(normalizeAuthReturnPath('/me/content?page=0'), null);
  assert.equal(normalizeAuthReturnPath('/me/content?from=desktop'), null);
  assert.equal(normalizeAuthReturnPath('/me/history?page=abc'), null);
  assert.equal(normalizeAuthReturnPath('/me/history#latest'), null);
  assert.equal(normalizeAuthReturnPath('/me/attachments?businessType=Secret'), null);
  assert.equal(normalizeAuthReturnPath('/me/attachments?keyword=a&keyword=b'), null);
  assert.equal(normalizeAuthReturnPath('/me/attachments?page=0'), null);
  assert.equal(normalizeAuthReturnPath('/me/experience?page=0'), null);
  assert.equal(normalizeAuthReturnPath('/me/experience?tab=stats'), null);
  assert.equal(normalizeAuthReturnPath('/me/reports?page=0'), null);
  assert.equal(normalizeAuthReturnPath('/me/reports?status=resolved'), null);
  assert.equal(normalizeAuthReturnPath('/me/appeals?case=bad%2Fid'), null);
  assert.equal(normalizeAuthReturnPath('/me/appeals?appeal=a&appeal=b'), null);
  assert.equal(normalizeAuthReturnPath('/pet?from=me'), null);
  assert.equal(normalizeAuthReturnPath('/pet#care'), null);
  assert.equal(normalizeAuthReturnPath('/farm?userId=20001'), null);
  assert.equal(normalizeAuthReturnPath('/farm#harvest'), null);
  assert.equal(normalizeAuthReturnPath('/shop/product/2042219067430928384'), null);
  assert.equal(normalizeAuthReturnPath('/shop/product/2042219067430928384?intent=read'), null);
  assert.equal(normalizeAuthReturnPath('/shop/product/2042219067430928384?intent=review&from=discover'), null);
  assert.equal(normalizeAuthReturnPath('/shop/product/2042219067430928384?intent=review&intent=review'), null);
  assert.equal(normalizeAuthReturnPath('/shop/product/2042219067430928384?intent=purchase&from=discover'), null);
  assert.equal(normalizeAuthReturnPath('/shop/product/2042219067430928384?intent=purchase&intent=purchase'), null);
  assert.equal(normalizeAuthReturnPath('/shop/product/2042219067430928384?intent=purchase#confirm'), null);
  assert.equal(normalizeAuthReturnPath('/shop/order/0'), null);
  assert.equal(normalizeAuthReturnPath('/shop/order/02042219067430928385'), null);
  assert.equal(normalizeAuthReturnPath('/shop/order/2042219067430928385?from=notice'), null);
  assert.equal(normalizeAuthReturnPath('/shop/orders?page=2'), null);
  assert.equal(normalizeAuthReturnPath('/shop/inventory?tab=benefits'), null);
  assert.equal(normalizeAuthReturnPath('/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f'), null);
  assert.equal(normalizeAuthReturnPath('/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?commentId=2042219067430928385&intent=edit'), null);
  assert.equal(normalizeAuthReturnPath('/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=comment&from=discover'), null);
  assert.equal(normalizeAuthReturnPath('/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=comment#discussion'), null);
  assert.equal(normalizeAuthReturnPath('/forum/compose?category=0'), null);
  assert.equal(normalizeAuthReturnPath('/forum/compose?category=2042219067430928384&from=forum'), null);
  assert.equal(normalizeAuthReturnPath('/forum/compose?category=2042219067430928384&category=2042219067430928385'), null);
  assert.equal(normalizeAuthReturnPath('/forum/compose#draft'), null);
  assert.equal(normalizeAuthReturnPath('/docs/mine?from=public'), null);
  assert.equal(normalizeAuthReturnPath('/docs/compose#draft'), null);
  assert.equal(normalizeAuthReturnPath('/docs/edit'), null);
  assert.equal(normalizeAuthReturnPath('/docs/edit/0'), null);
  assert.equal(normalizeAuthReturnPath('/docs/edit/02042219067430928384'), null);
  assert.equal(normalizeAuthReturnPath('/docs/edit/2042219067430928384?mode=full'), null);
  assert.equal(normalizeAuthReturnPath('/docs/revisions'), null);
  assert.equal(normalizeAuthReturnPath('/docs/revisions/abc'), null);
  assert.equal(normalizeAuthReturnPath('/docs/revisions/2042219067430928384#v1'), null);
  assert.equal(normalizeAuthReturnPath('/u/2042219067430928384'), null);
  assert.equal(normalizeAuthReturnPath('/u/0?intent=follow'), null);
  assert.equal(normalizeAuthReturnPath('/u/2042219067430928384?intent=read'), null);
  assert.equal(normalizeAuthReturnPath('/u/2042219067430928384?intent=follow&intent=follow'), null);
  assert.equal(normalizeAuthReturnPath('/u/2042219067430928384?intent=follow&from=forum'), null);
  assert.equal(normalizeAuthReturnPath('/u/2042219067430928384?intent=follow#profile'), null);
  assert.equal(normalizeAuthReturnPath('/u/2042219067430928384?intent=message&intent=message'), null);
  assert.equal(normalizeAuthReturnPath('/u/2042219067430928384?intent=message&from=profile'), null);
  assert.equal(normalizeAuthReturnPath('/u/2042219067430928384?intent=message#profile'), null);
  assert.equal(normalizeAuthReturnPath('/discover'), null);
  assert.equal(normalizeAuthReturnPath('/oidc/callback'), null);
  assert.equal(normalizeAuthReturnPath('https://radishx.com/desktop?app=shop'), null);
  assert.equal(normalizeAuthReturnPath('//radishx.com/desktop?app=shop'), null);
  assert.equal(normalizeAuthReturnPath('/desktop\\?app=shop'), null);
});

test('buildNotificationsReturnPath 应构造通知复访登录回流路径', () => {
  assert.equal(buildNotificationsReturnPath(), '/notifications');
});

test('buildPublicProfileFollowReturnPath 应构造受控公开主页关注回流路径', () => {
  assert.equal(
    buildPublicProfileFollowReturnPath('USR_018F6B6F7C7D70008F8F8F8F8F8F8F8F'),
    '/u/usr_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=follow',
  );
  assert.equal(buildPublicProfileFollowReturnPath('2042219067430928384'), '/u/2042219067430928384?intent=follow');
  assert.equal(buildPublicProfileFollowReturnPath('0'), null);
  assert.equal(buildPublicProfileFollowReturnPath('user'), null);
});

test('buildPublicProfileMessageReturnPath 应构造受控公开主页私聊回流路径', () => {
  assert.equal(
    buildPublicProfileMessageReturnPath('USR_018F6B6F7C7D70008F8F8F8F8F8F8F8F'),
    '/u/usr_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=message',
  );
  assert.equal(buildPublicProfileMessageReturnPath('2042219067430928384'), '/u/2042219067430928384?intent=message');
  assert.equal(buildPublicProfileMessageReturnPath('0'), null);
  assert.equal(buildPublicProfileMessageReturnPath('user'), null);
});

test('buildMessagesReturnPath 应构造消息复访登录回流路径', () => {
  assert.equal(buildMessagesReturnPath(), '/messages');
  assert.equal(
    buildMessagesReturnPath({
      channelId: '2042219067430928390',
      messageId: '2042219067430928391',
    }),
    '/messages?channelId=2042219067430928390&messageId=2042219067430928391',
  );
  assert.equal(buildMessagesReturnPath({ channelId: '0' }), null);
  assert.equal(buildMessagesReturnPath({ messageId: '2042219067430928391' }), null);
});

test('buildMeReturnPath 应构造我的状态登录回流路径', () => {
  assert.equal(buildMeReturnPath(), '/me');
});

test('资产正式 Web 返回路径应只构造受控资产入口', () => {
  assert.equal(buildMeAssetsReturnPath(), '/me/assets');
  assert.equal(buildMeAssetTransactionsReturnPath(), '/me/assets/transactions');
});

test('个人中心正式 Web 返回路径应只构造受控子入口', () => {
  assert.equal(buildMeContentReturnPath(), '/me/content');
  assert.equal(buildMeContentReturnPath({ tab: 'comments', page: 3 }), '/me/content?tab=comments&page=3');
  assert.equal(buildMeContentReturnPath({ tab: 'bookmarks', page: 2 }), '/me/content?tab=bookmarks&page=2');
  assert.equal(buildMeContentReturnPath({ tab: 'quick-replies', page: '2' }), '/me/content?tab=quick-replies&page=2');
  assert.equal(buildMeContentReturnPath({ tab: 'likes' as never }), null);
  assert.equal(buildMeContentReturnPath({ page: '0' }), null);
  assert.equal(buildMeHistoryReturnPath(), '/me/history');
  assert.equal(buildMeHistoryReturnPath({ page: 2 }), '/me/history?page=2');
  assert.equal(buildMeHistoryReturnPath({ page: 'abc' }), null);
  assert.equal(buildMeAttachmentsReturnPath(), '/me/attachments');
  assert.equal(
    buildMeAttachmentsReturnPath({ businessType: 'Document', keyword: ' guide ', page: 4 }),
    '/me/attachments?businessType=Document&keyword=guide&page=4',
  );
  assert.equal(buildMeAttachmentsReturnPath({ businessType: 'Secret' as never }), null);
  assert.equal(buildMeAttachmentsReturnPath({ page: 0 }), null);
  assert.equal(buildMeExperienceReturnPath(), '/me/experience');
  assert.equal(buildMeExperienceReturnPath({ page: '5' }), '/me/experience?page=5');
  assert.equal(buildMeExperienceReturnPath({ page: '0' }), null);
  assert.equal(buildMeReportsReturnPath(), '/me/reports');
  assert.equal(buildMeReportsReturnPath({ page: 3 }), '/me/reports?page=3');
  assert.equal(buildMeReportsReturnPath({ page: '0' }), null);
  assert.equal(buildMeBlockedReturnPath(), '/me/blocked');
  assert.equal(buildMeBlockedReturnPath({ page: 3 }), '/me/blocked?page=3');
  assert.equal(buildMeBlockedReturnPath({ page: '0' }), null);
  assert.equal(buildMeAppealsReturnPath(), '/me/appeals');
  assert.equal(
    buildMeAppealsReturnPath({ page: 2, casePublicId: 'case_public' }),
    '/me/appeals?page=2&case=case_public',
  );
  assert.equal(
    buildMeAppealsReturnPath({ appealPublicId: 'appeal_public' }),
    '/me/appeals?appeal=appeal_public',
  );
  assert.equal(buildMeAppealsReturnPath({ appealPublicId: 'bad/id' }), null);
});

test('buildPetReturnPath 应构造电子宠物登录回流路径', () => {
  assert.equal(buildPetReturnPath(), '/pet');
});

test('商城正式 Web 返回路径应保留购买、订单和库存上下文', () => {
  assert.equal(
    buildShopProductPurchaseReturnPath('2042219067430928384'),
    '/shop/product/2042219067430928384?intent=purchase',
  );
  assert.equal(buildShopProductPurchaseReturnPath(12), '/shop/product/12?intent=purchase');
  assert.equal(buildShopProductPurchaseReturnPath(0), null);
  assert.equal(buildShopProductPurchaseReturnPath('02042219067430928384'), null);
  assert.equal(buildShopProductPurchaseReturnPath('abc'), null);
  assert.equal(
    buildShopProductReviewReturnPath('2042219067430928384'),
    '/shop/product/2042219067430928384?intent=review',
  );
  assert.equal(buildShopProductReviewReturnPath('0'), null);
  assert.equal(buildShopProductReviewReturnPath('abc'), null);
  assert.equal(buildShopOrdersReturnPath(), '/shop/orders');
  assert.equal(buildShopOrderReturnPath('2042219067430928385'), '/shop/order/2042219067430928385');
  assert.equal(buildShopOrderReturnPath(15), '/shop/order/15');
  assert.equal(buildShopOrderReturnPath('0'), null);
  assert.equal(buildShopOrderReturnPath('02042219067430928385'), null);
  assert.equal(buildShopOrderReturnPath('abc'), null);
  assert.equal(buildShopInventoryReturnPath(), '/shop/inventory');
});

test('文档作者正式 Web 返回路径应保留作者台、创建、编辑和修订上下文', () => {
  assert.equal(buildDocsAuthorMineReturnPath(), '/docs/mine');
  assert.equal(buildDocsAuthorComposeReturnPath(), '/docs/compose');
  assert.equal(buildDocsAuthorEditReturnPath('2042219067430928384'), '/docs/edit/2042219067430928384');
  assert.equal(buildDocsAuthorEditReturnPath(12), '/docs/edit/12');
  assert.equal(buildDocsAuthorEditReturnPath('0'), null);
  assert.equal(buildDocsAuthorEditReturnPath('02042219067430928384'), null);
  assert.equal(buildDocsAuthorEditReturnPath('abc'), null);
  assert.equal(buildDocsAuthorRevisionsReturnPath('2042219067430928384'), '/docs/revisions/2042219067430928384');
  assert.equal(buildDocsAuthorRevisionsReturnPath(12), '/docs/revisions/12');
  assert.equal(buildDocsAuthorRevisionsReturnPath('0'), null);
  assert.equal(buildDocsAuthorRevisionsReturnPath('02042219067430928384'), null);
  assert.equal(buildDocsAuthorRevisionsReturnPath('abc'), null);
});

test('buildCircleReturnPath 应构造圈子登录回流路径并收敛默认参数', () => {
  assert.equal(buildCircleReturnPath(), '/circle');
  assert.equal(buildCircleReturnPath({ tab: 'feed', page: 1 }), '/circle');
  assert.equal(buildCircleReturnPath({ tab: 'following' }), '/circle?tab=following');
  assert.equal(buildCircleReturnPath({ tab: 'followers', page: 3 }), '/circle?tab=followers&page=3');
  assert.equal(buildCircleReturnPath({ page: '0' }), null);
  assert.equal(buildCircleReturnPath({ page: 'abc' }), null);
});

test('rememberAuthReturnPath 和 consumeAuthReturnPath 应一次性保存并消费合法路径', () => {
  const storage = new MemoryStorage();

  assert.equal(rememberAuthReturnPath('/desktop?app=shop&productId=2042219067430928384', storage), true);
  assert.equal(consumeAuthReturnPath(storage), '/desktop?app=shop&productId=2042219067430928384');
  assert.equal(consumeAuthReturnPath(storage, '/discover'), '/discover');
});

test('rememberAuthReturnPath 应拒绝非法路径且不覆盖已有合法路径', () => {
  const storage = new MemoryStorage();

  assert.equal(rememberAuthReturnPath('/desktop?app=shop&productId=2042219067430928384', storage), true);
  assert.equal(rememberAuthReturnPath('/shop/product/2042219067430928384', storage), false);
  assert.equal(consumeAuthReturnPath(storage), '/desktop?app=shop&productId=2042219067430928384');
});

test('buildCurrentDesktopReturnPath 只从当前 desktop 路径构造登录回流路径', () => {
  assert.equal(
    buildCurrentDesktopReturnPath({
      pathname: '/desktop',
      search: '?app=forum&postId=2042219067430928384',
      hash: '#comments',
    }),
    '/desktop?app=forum&postId=2042219067430928384#comments',
  );
  assert.equal(
    buildCurrentDesktopReturnPath({
      pathname: '/desktop/',
      search: '?app=shop&view=orders',
    }),
    '/desktop/?app=shop&view=orders',
  );
  assert.equal(buildCurrentDesktopReturnPath({ pathname: '/discover', search: '?from=desktop' }), null);
  assert.equal(buildCurrentDesktopReturnPath(null), null);
});

test('buildDesktopShopProductReturnPath 应构造商品上下文恢复路径并拒绝非法商品 ID', () => {
  assert.equal(
    buildDesktopShopProductReturnPath('2042219067430928384'),
    '/desktop?app=shop&productId=2042219067430928384',
  );
  assert.equal(
    buildDesktopShopProductReturnPath('2042219067430928384', { intent: 'purchase' }),
    '/desktop?app=shop&productId=2042219067430928384&intent=purchase',
  );
  assert.equal(buildDesktopShopProductReturnPath(12), '/desktop?app=shop&productId=12');
  assert.equal(buildDesktopShopProductReturnPath(0), null);
  assert.equal(buildDesktopShopProductReturnPath('02042219067430928384'), null);
  assert.equal(buildDesktopShopProductReturnPath('abc'), null);
});

test('商城订单和背包返回路径应保持字符串 ID 并收敛到 desktop 深链', () => {
  assert.equal(
    buildDesktopShopOrderReturnPath('2042219067430928385'),
    '/desktop?app=shop&orderId=2042219067430928385',
  );
  assert.equal(buildDesktopShopOrderReturnPath(15), '/desktop?app=shop&orderId=15');
  assert.equal(buildDesktopShopOrderReturnPath('0'), null);
  assert.equal(buildDesktopShopOrderReturnPath('02042219067430928385'), null);
  assert.equal(buildDesktopShopOrderReturnPath('abc'), null);
  assert.equal(buildDesktopShopPrivateViewReturnPath('orders'), '/desktop?app=shop&view=orders');
  assert.equal(buildDesktopShopPrivateViewReturnPath('inventory'), '/desktop?app=shop&view=inventory');
});

test('论坛返回路径应支持工作台首页、帖子和评论上下文', () => {
  assert.equal(buildDesktopForumReturnPath(), '/desktop?app=forum');
  assert.equal(
    buildDesktopForumPostReturnPath({ postId: '2042219067430928384' }),
    '/desktop?app=forum&postId=2042219067430928384',
  );
  assert.equal(
    buildDesktopForumPostReturnPath({
      postPublicId: 'PST_018F6B6F7C7D70008F8F8F8F8F8F8F8F',
      commentId: '2042219067430928385',
      intent: 'comment',
    }),
    '/desktop?app=forum&postPublicId=pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f&commentId=2042219067430928385&intent=comment',
  );
  assert.equal(
    buildDesktopForumPostReturnPath({
      postPublicId: 'PST_018F6B6F7C7D70008F8F8F8F8F8F8F8F',
      intent: 'quickReply',
    }),
    '/desktop?app=forum&postPublicId=pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f&intent=quickReply',
  );
  assert.equal(buildDesktopForumPostReturnPath({ postId: 0 }), null);
  assert.equal(buildDesktopForumPostReturnPath({ postPublicId: 'post-42' }), null);
  assert.equal(
    buildDesktopForumPostReturnPath({
      postId: '2042219067430928384',
      commentId: 'comment-1',
    }),
    null,
  );
});

test('公开论坛返回路径只支持受控发帖、评论和作者态登录意图', () => {
  assert.equal(buildPublicForumComposeReturnPath(), '/forum/compose');
  assert.equal(
    buildPublicForumComposeReturnPath({ categoryId: '2042219067430928384' }),
    '/forum/compose?category=2042219067430928384',
  );
  assert.equal(buildPublicForumComposeReturnPath({ categoryId: '0' }), null);
  assert.equal(buildPublicForumComposeReturnPath({ categoryId: 'category-1' }), null);
  assert.equal(
    buildPublicForumPostReturnPath({
      postPublicId: 'PST_018F6B6F7C7D70008F8F8F8F8F8F8F8F',
      commentId: '2042219067430928385',
      intent: 'comment',
    }),
    '/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?commentId=2042219067430928385&intent=comment',
  );
  assert.equal(
    buildPublicForumPostReturnPath({
      postId: '2042219067430928384',
      intent: 'quickReply',
    }),
    '/forum/post/2042219067430928384?intent=quickReply',
  );
  assert.equal(
    buildPublicForumPostReturnPath({
      postId: '2042219067430928384',
      intent: 'answer',
    }),
    '/forum/post/2042219067430928384?intent=answer',
  );
  assert.equal(
    buildPublicForumPostReturnPath({
      postId: '2042219067430928384',
      intent: 'edit',
    }),
    '/forum/post/2042219067430928384?intent=edit',
  );
  assert.equal(
    buildPublicForumPostReturnPath({
      postId: '2042219067430928384',
      intent: 'history',
    }),
    '/forum/post/2042219067430928384?intent=history',
  );
  assert.equal(
    buildPublicForumPostReturnPath({
      postPublicId: 'PST_018F6B6F7C7D70008F8F8F8F8F8F8F8F',
      intent: 'reward',
    }),
    '/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=reward',
  );
  assert.equal(
    buildPublicForumPostReturnPath({
      postPublicId: 'PST_018F6B6F7C7D70008F8F8F8F8F8F8F8F',
      intent: 'bookmark',
    }),
    '/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=bookmark',
  );
  assert.equal(
    buildPublicForumPostReturnPath({
      postPublicId: 'PST_018F6B6F7C7D70008F8F8F8F8F8F8F8F',
      commentId: '2042219067430928385',
      intent: 'reward',
    }),
    '/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?commentId=2042219067430928385&intent=reward',
  );
  assert.equal(buildPublicForumPostReturnPath({ postId: '0', intent: 'comment' }), null);
  assert.equal(buildPublicForumPostReturnPath({ postPublicId: 'post-42', intent: 'comment' }), null);
  assert.equal(
    buildPublicForumPostReturnPath({
      postId: '2042219067430928384',
      commentId: 'comment-1',
      intent: 'comment',
    }),
    null,
  );
  assert.equal(
    buildPublicForumPostReturnPath({
      postId: '2042219067430928384',
      commentId: '2042219067430928385',
      intent: 'history',
    }),
    null,
  );
});
