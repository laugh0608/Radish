import { createApiResponseError } from './api-response-error';
import { apiGet, apiPost, apiPut } from './client';
import type { ParsedApiResponse } from './types';

export interface IntegrationApiKeyCredentialVo {
  voKeyId: string;
  voRevision: string;
  voCreatedAtUtc: string;
  voExpiresAtUtc: string;
  voRetiresAtUtc?: string | null;
  voRevokedAtUtc?: string | null;
  voState: 'Active' | 'Disabled' | 'Expired' | 'Retiring' | 'Revoked';
}

export interface IntegrationApiKeyAuditVo {
  voId: string;
  voKeyId?: string | null;
  voReplacementKeyId?: string | null;
  voAction: 'Enable' | 'Disable' | 'Issue' | 'Rotate' | 'Revoke';
  voOperatorId: string;
  voReason: string;
  voOccurredAtUtc: string;
}

export interface IntegrationApiKeyPolicyVo {
  voAvailable: boolean;
  voApplicationEligible: boolean;
  voEnabled: boolean;
  voRevision: string;
  voScope: string;
  voRequestsPerMinute: number;
  voKeys: IntegrationApiKeyCredentialVo[];
  voAudit: IntegrationApiKeyAuditVo[];
}

export interface IntegrationApiKeyIssuedVo {
  voKey: IntegrationApiKeyCredentialVo;
  voSecret: string;
}

interface IssueRequest {
  validDays: number;
  expectedPolicyRevision: string;
  reason: string;
}

interface RotateRequest extends IssueRequest {
  expectedRevision: string;
  overlapMinutes: number;
}

interface RevokeRequest {
  expectedRevision: string;
  reason: string;
}

const auth = { withAuth: true };
const base = '/api/v1/IntegrationApiKey';

function route(action: string, applicationId: string, keyId?: string) {
  return `${base}/${action}/${encodeURIComponent(applicationId)}${keyId ? `/${encodeURIComponent(keyId)}` : ''}`;
}

async function required<T>(pending: Promise<ParsedApiResponse<T>>): Promise<T> {
  const response = await pending;
  if (!response.ok || response.data == null) throw createApiResponseError(response, 'API Key request failed');
  return response.data;
}

async function complete(pending: Promise<ParsedApiResponse<unknown>>): Promise<void> {
  const response = await pending;
  if (!response.ok) throw createApiResponseError(response, 'API Key request failed');
}

export const integrationApiKeyApi = {
  getPolicy(applicationId: string) {
    return required(apiGet<IntegrationApiKeyPolicyVo>(route('GetPolicy', applicationId), auth));
  },
  setPolicy(applicationId: string, request: { enabled: boolean; expectedRevision: string; reason: string }) {
    return complete(apiPut(route('SetPolicy', applicationId), request, auth));
  },
  issue(applicationId: string, request: IssueRequest) {
    return required(apiPost<IntegrationApiKeyIssuedVo>(route('Issue', applicationId), request, auth));
  },
  rotate(applicationId: string, keyId: string, request: RotateRequest) {
    return required(apiPost<IntegrationApiKeyIssuedVo>(route('Rotate', applicationId, keyId), request, auth));
  },
  revoke(applicationId: string, keyId: string, request: RevokeRequest) {
    return complete(apiPost(route('Revoke', applicationId, keyId), request, auth));
  },
};
