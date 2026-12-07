import { apiGet, apiPost, apiPut } from './client';
import { createApiResponseError } from './api-response-error';

export const FIRST_PUBLIC_TOPIC_BADGE = 'first-public-topic';

export interface PublicCommunityBadgeVo {
  voBadgeKey: string;
  voGrantedAtUtc: string;
  voSourcePostPublicId: string | null;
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

export async function getAdminCommunityBadges(userId: string): Promise<CommunityBadgeAdminVo> {
  const response = await apiGet<CommunityBadgeAdminVo>(`${base}/AdminGetUser?userId=${encodeURIComponent(userId)}`, auth);
  if (!response.ok || !response.data) throw createApiResponseError(response, requestFailed);
  return response.data;
}

export async function changeCommunityBadgeGrant(
  userId: string, previous: CommunityBadgeVo | null, grant: boolean, reason: string,
): Promise<CommunityBadgeVo> {
  const response = await apiPost<CommunityBadgeVo>(`${base}/AdminChangeGrant`, {
    userId,
    badgeKey: previous?.voBadgeKey ?? FIRST_PUBLIC_TOPIC_BADGE,
    grant,
    reason,
    expectedRevision: previous?.voRevision ?? '0',
  }, auth);
  if (!response.ok || !response.data) throw createApiResponseError(response, requestFailed);
  return response.data;
}

export async function getAdminCommunityBadgeRule(): Promise<CommunityBadgeRuleVo> {
  const response = await apiGet<CommunityBadgeRuleVo>(`${base}/AdminGetRule`, auth);
  if (!response.ok || !response.data) throw createApiResponseError(response, requestFailed);
  return response.data;
}

export async function setAdminCommunityBadgeRule(
  previous: CommunityBadgeRuleVo, reason: string,
): Promise<CommunityBadgeRuleVo> {
  const response = await apiPut<CommunityBadgeRuleVo>(`${base}/AdminSetRule`, {
    isEnabled: !previous.voIsEnabled,
    reason,
    expectedRevision: previous.voRevision,
  }, auth);
  if (!response.ok || !response.data) throw createApiResponseError(response, requestFailed);
  return response.data;
}
