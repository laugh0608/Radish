import { apiGet, apiPost, apiPut } from './client';
import { createApiResponseError } from './api-response-error';

export const FIRST_PUBLIC_TOPIC_BADGE = 'first-public-topic';
export const FIRST_PUBLIC_ACCEPTED_ANSWER_BADGE = 'first-public-accepted-answer';
export const FIRST_PUBLIC_WIKI_CONTRIBUTION_BADGE = 'first-public-wiki-contribution';

export interface PublicCommunityBadgeVo {
  voBadgeKey: string;
  voGrantedAtUtc: string;
  voSourcePostPublicId: string | null;
  voSourceAnswerPublicId?: string | null;
  voSourceWikiSlug?: string | null;
}

export interface CommunityBadgeVo extends PublicCommunityBadgeVo {
  voIsPublic: boolean;
  voIsRevoked: boolean;
  voRevision: string;
}

export interface CommunityBadgeActionVo {
  voBadgeKey: string;
  voActionType: string;
  voOperatorId: string;
  voReason: string | null;
  voRevision: string;
  voOccurredAtUtc: string;
}

export interface CommunityBadgeAdminVo {
  voGrant: CommunityBadgeVo | null;
  voActions: CommunityBadgeActionVo[];
}

export interface CommunityBadgeRuleVo {
  voBadgeKey: string;
  voIsEnabled: boolean;
  voRevision: string;
  voActions: CommunityBadgeActionVo[];
}

const base = '/api/v1/CommunityBadge';
const auth = { withAuth: true };
const requestFailed = 'Community badge request failed';

export async function getMyCommunityBadges(): Promise<CommunityBadgeVo[]> {
  const response = await apiGet<CommunityBadgeVo[]>(`${base}/GetMine`, auth);
  if (!response.ok || !response.data) throw createApiResponseError(response, requestFailed);
  return response.data;
}

export async function setCommunityBadgeVisibility(badge: CommunityBadgeVo, isPublic: boolean): Promise<CommunityBadgeVo> {
  const response = await apiPut<CommunityBadgeVo>(`${base}/SetVisibility`, {
    badgeKey: badge.voBadgeKey,
    isPublic,
    expectedRevision: badge.voRevision,
  }, auth);
  if (!response.ok || !response.data) throw createApiResponseError(response, requestFailed);
  return response.data;
}

export async function getAdminCommunityBadges(
  userId: string, badgeKey = FIRST_PUBLIC_TOPIC_BADGE,
): Promise<CommunityBadgeAdminVo> {
  const query = new URLSearchParams({ userId, badgeKey });
  const response = await apiGet<CommunityBadgeAdminVo>(`${base}/AdminGetUser?${query}`, auth);
  if (!response.ok || !response.data) throw createApiResponseError(response, requestFailed);
  return response.data;
}

export async function changeCommunityBadgeGrant(
  userId: string, previous: CommunityBadgeVo | null, grant: boolean, reason: string,
  badgeKey = previous?.voBadgeKey ?? FIRST_PUBLIC_TOPIC_BADGE,
): Promise<CommunityBadgeVo> {
  const response = await apiPost<CommunityBadgeVo>(`${base}/AdminChangeGrant`, {
    userId,
    badgeKey,
    grant,
    reason,
    expectedRevision: previous?.voRevision ?? '0',
  }, auth);
  if (!response.ok || !response.data) throw createApiResponseError(response, requestFailed);
  return response.data;
}

export async function getAdminCommunityBadgeRule(badgeKey = FIRST_PUBLIC_TOPIC_BADGE): Promise<CommunityBadgeRuleVo> {
  const query = new URLSearchParams({ badgeKey });
  const response = await apiGet<CommunityBadgeRuleVo>(`${base}/AdminGetRule?${query}`, auth);
  if (!response.ok || !response.data) throw createApiResponseError(response, requestFailed);
  return response.data;
}

export async function setAdminCommunityBadgeRule(
  previous: CommunityBadgeRuleVo, reason: string,
): Promise<CommunityBadgeRuleVo> {
  const response = await apiPut<CommunityBadgeRuleVo>(`${base}/AdminSetRule`, {
    badgeKey: previous.voBadgeKey,
    isEnabled: !previous.voIsEnabled,
    reason,
    expectedRevision: previous.voRevision,
  }, auth);
  if (!response.ok || !response.data) throw createApiResponseError(response, requestFailed);
  return response.data;
}
