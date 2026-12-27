/**
 * 用户相关的 API 调用
 * 直接使用后端 Vo 字段名，不做映射
 */

import { apiGet, apiPost, configureApiClient, createApiResponseError } from '@radish/http';
import type { PublicCommunityBadgeVo } from '@radish/http';
import type { TFunction } from 'i18next';
import { getApiBaseUrl } from '@/config/env';
import type { UserAdornment } from '@/types/userAdornment';

// 配置 API 客户端
configureApiClient({
  baseUrl: getApiBaseUrl(),
});

/**
 * 用户提及选项（使用 vo 前缀，与后端 VO 保持一致）
 */
export interface UserMentionOption {
  voId: string;  // 后端返回 long 类型会被序列化为字符串
  voPublicId?: string | null;
  voPublicIndex?: string | number | null;
  voUserName: string;
  voDisplayName?: string | null;
  voDisplayHandle?: string | null;
  voAvatar?: string | null;
}

export interface VoPagedResult<T> {
  voItems: T[];
  voTotal: number;
  voPageIndex: number;
  voPageSize: number;
}

export type LongId = string;
export type PublicUserIdentifier = string;

export interface PageModel<T> {
  page: number;
  pageSize: number;
  dataCount: number;
  pageCount: number;
  data: T[];
}

export interface UserBrowseHistoryItem {
  voId: LongId;
  voTargetType: 'Post' | 'Product' | 'Wiki' | string;
  voTargetTypeDisplay: string;
  voTargetId: LongId;
  voTargetSlug?: string | null;
  voTitle: string;
  voSummary?: string | null;
  voCoverImage?: string | null;
  voRoutePath?: string | null;
  voViewCount: number;
  voLastViewTime: string;
}

export interface PublicUserProfile {
  voUserId: LongId;
  voPublicId?: string | null;
  voPublicIndex?: string | number | null;
  voUserName: string;
  voDisplayName?: string | null;
  voDisplayHandle?: string | null;
  voCreateTime: string;
  voCurrentLevel: number;
  voCurrentLevelName: string;
  voAvatarUrl?: string | null;
  voAvatarThumbnailUrl?: string | null;
  voAdornment?: UserAdornment | null;
  voCommunityBadges?: PublicCommunityBadgeVo[];
  voPet?: PublicPetCard | null;
}

export interface PublicPetAdornment {
  voBackgroundKey?: string | null;
  voToyKey?: string | null;
}

export interface PublicPetCard {
  voPublicId: string;
  voName: string;
  voSpeciesKey: string;
  voShapeKey: string;
  voGrowthStage: number;
  voMood: string;
  voAdornment?: PublicPetAdornment | null;
}

export interface PublicUserStats {
  voPostCount: number;
  voCommentCount: number;
  voTotalLikeCount: number;
  voPostLikeCount: number;
  voCommentLikeCount: number;
}

export interface MyProfileInfo {
  voUserId: LongId;
  voPublicId?: string | null;
  voPublicIndex?: string | number | null;
  voDisplayName?: string | null;
  voDisplayHandle?: string | null;
  voUserName: string;
  voUserEmail: string;
  voSex: number;
  voAge: number;
  voBirth?: string | null;
  voAddress: string;
  voCreateTime: string;
  voAvatarAttachmentId?: string | null;
  voAvatarUrl?: string | null;
  voAvatarThumbnailUrl?: string | null;
}

export interface UpdateMyProfileRequest {
  userName?: string;
  userEmail?: string;
  sex?: number;
  age?: number;
  birth?: string | null;
  address?: string;
}

export interface PublicUserPost {
  voId: LongId;
  voPublicId?: string | null;
  voTitle: string;
  voSummary?: string | null;
  voContent: string;
  voCategoryName?: string | null;
  voViewCount: number;
  voLikeCount: number;
  voCommentCount: number;
  voCreateTime: string;
}

export interface PublicUserComment {
  voId: LongId;
  voPostId: LongId;
  voPostPublicId?: string | null;
  voContent: string;
  voLikeCount: number;
  voCreateTime: string;
  voReplyToUserName?: string | null;
  voReplyToCommentSnapshot?: string | null;
}

export interface UserPost {
  voId: LongId;
  voPublicId?: string | null;
  voTitle: string;
  voContent: string;
  voViewCount: number;
  voLikeCount: number;
  voCommentCount: number;
  voCreateTime: string;
}

export interface UserComment {
  voId: LongId;
  voContent: string;
  voPostId: LongId;
  voPostPublicId?: string | null;
  voLikeCount: number;
  voCreateTime: string;
}

/**
 * 搜索用户（用于@提及功能）
 * @param keyword 搜索关键词
 * @param limit 返回结果数量限制（默认10）
 * @param t i18n 翻译函数
 * @returns 用户列表
 */
export async function searchUsersForMention(
  keyword: string,
  t: TFunction,
  limit: number = 10
): Promise<UserMentionOption[]> {
  if (!keyword.trim()) {
    return [];
  }

  const response = await apiGet<UserMentionOption[]>(
    `/api/v1/User/SearchForMention?keyword=${encodeURIComponent(keyword)}&limit=${limit}`,
    { withAuth: true }
  );

  if (!response.ok || !response.data) {
    throw createApiResponseError(
      response.messageKey ? response : { ...response, message: undefined },
      t('forum.mention.searchFailed'),
    );
  }

  // 直接返回后端数据，不做字段映射
  return response.data;
}

export async function getMyBrowseHistory(
  pageIndex: number = 1,
  pageSize: number = 10
): Promise<VoPagedResult<UserBrowseHistoryItem>> {
  const response = await apiGet<VoPagedResult<UserBrowseHistoryItem>>(
    `/api/v1/User/GetMyBrowseHistory?pageIndex=${pageIndex}&pageSize=${pageSize}`,
    { withAuth: true }
  );

  if (!response.ok || !response.data) {
    throw new Error(response.message || '加载浏览记录失败');
  }

  return response.data;
}

export async function getUserPosts(
  userId: LongId,
  pageIndex: number = 1,
  pageSize: number = 10
): Promise<PageModel<UserPost>> {
  const response = await apiGet<PageModel<UserPost>>(
    `/api/v1/Post/GetUserPosts?userId=${encodeURIComponent(String(userId))}&pageIndex=${pageIndex}&pageSize=${pageSize}`,
    { withAuth: true }
  );

  if (!response.ok || !response.data) {
    throw new Error(response.message || '加载帖子失败');
  }

  return response.data;
}

export async function getUserComments(
  userId: LongId,
  pageIndex: number = 1,
  pageSize: number = 10
): Promise<PageModel<UserComment>> {
  const response = await apiGet<PageModel<UserComment>>(
    `/api/v1/Comment/GetUserComments?userId=${encodeURIComponent(String(userId))}&pageIndex=${pageIndex}&pageSize=${pageSize}`,
    { withAuth: true }
  );

  if (!response.ok || !response.data) {
    throw new Error(response.message || '加载评论失败');
  }

  return response.data;
}

export async function getPublicProfile(identifier: PublicUserIdentifier): Promise<PublicUserProfile> {
  const response = await apiGet<PublicUserProfile>(
    `/api/v1/User/GetPublicProfile?identifier=${encodeURIComponent(String(identifier))}`
  );

  if (!response.ok || !response.data) {
    throw createApiResponseError(response, '加载公开资料失败');
  }

  return response.data;
}

export async function getPublicUserStats(identifier: PublicUserIdentifier): Promise<PublicUserStats> {
  const response = await apiGet<PublicUserStats>(
    `/api/v1/User/GetPublicUserStats?identifier=${encodeURIComponent(String(identifier))}`
  );

  if (!response.ok || !response.data) {
    throw createApiResponseError(response, '加载用户统计失败');
  }

  return response.data;
}

export async function getMyProfile(t: TFunction): Promise<MyProfileInfo> {
  const response = await apiGet<MyProfileInfo>('/api/v1/User/GetMyProfile', { withAuth: true });

  if (!response.ok || !response.data) {
    throw createApiResponseError(response, t('profile.authority.profileLoadFailed'));
  }

  return response.data;
}

export async function updateMyProfile(
  request: UpdateMyProfileRequest,
  t: TFunction,
): Promise<void> {
  const response = await apiPost<null>('/api/v1/User/UpdateMyProfile', request, { withAuth: true });

  if (!response.ok) {
    throw createApiResponseError(response, t('profile.info.saveFailed'));
  }
}

export async function getUserStats(userId: LongId, t: TFunction): Promise<PublicUserStats> {
  const response = await apiGet<PublicUserStats>(
    `/api/v1/User/GetUserStats?userId=${encodeURIComponent(String(userId))}`,
    { withAuth: true },
  );

  if (!response.ok || !response.data) {
    throw createApiResponseError(response, t('profile.authority.statsLoadFailed'));
  }

  return response.data;
}

export async function getPublicUserPosts(
  identifier: PublicUserIdentifier,
  pageIndex: number = 1,
  pageSize: number = 10
): Promise<PageModel<PublicUserPost>> {
  const response = await apiGet<PageModel<PublicUserPost>>(
    `/api/v1/Post/GetPublicUserPosts?identifier=${encodeURIComponent(String(identifier))}&pageIndex=${pageIndex}&pageSize=${pageSize}`
  );

  if (!response.ok || !response.data) {
    throw createApiResponseError(response, '加载用户帖子失败');
  }

  return response.data;
}

export async function getPublicUserComments(
  identifier: PublicUserIdentifier,
  pageIndex: number = 1,
  pageSize: number = 10
): Promise<PageModel<PublicUserComment>> {
  const response = await apiGet<PageModel<PublicUserComment>>(
    `/api/v1/Comment/GetPublicUserComments?identifier=${encodeURIComponent(String(identifier))}&pageIndex=${pageIndex}&pageSize=${pageSize}`
  );

  if (!response.ok || !response.data) {
    throw createApiResponseError(response, '加载用户评论失败');
  }

  return response.data;
}
