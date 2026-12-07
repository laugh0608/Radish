import { createApiResponseError } from './api-response-error';
import { apiGet, apiPost } from './client';

export type FarmActionKind = 'ClaimSeed' | 'Plant' | 'Harvest';

export interface FarmVo {
  voRevision: string;
  voPlotState: 'Empty' | 'Growing' | 'Ready';
  voCropKey: string | null;
  voServerNowUtc: string;
  voPlantedAtUtc: string | null;
  voReadyAtUtc: string | null;
  voGrowSeconds: number;
  voSeedCount: string;
  voCropCount: string;
}

export interface FarmOperation {
  operationId: string;
  expectedRevision: string;
}

export interface FarmMutationVo {
  voFarm: FarmVo;
  voAction: {
    voOperationId: string;
    voKind: FarmActionKind;
    voResultRevision: string;
    voSeedDelta: number;
    voCropDelta: number;
    voOccurredAtUtc: string;
  };
}

const base = '/api/v1/Farm';

export async function getMyFarm(signal?: AbortSignal): Promise<FarmVo> {
  const response = await apiGet<FarmVo>(`${base}/GetMine`, { withAuth: true, signal });
  if (!response.ok || !response.data) throw createApiResponseError(response, 'Farm state unavailable');
  return response.data;
}

export async function applyFarmAction(kind: FarmActionKind, operation: FarmOperation): Promise<FarmMutationVo> {
  const response = await apiPost<FarmMutationVo>(`${base}/${kind}`, operation, { withAuth: true });
  if (!response.ok || !response.data) throw createApiResponseError(response, 'Farm action unavailable');
  return response.data;
}
