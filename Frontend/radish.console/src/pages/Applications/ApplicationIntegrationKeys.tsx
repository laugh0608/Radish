import { useEffect, useId, useRef, useState } from 'react';
import { useTranslation } from 'react-i18next';
import {
  integrationApiKeyApi,
  type IntegrationApiKeyCredentialVo,
  type IntegrationApiKeyPolicyVo,
} from '@radish/http';
import { AntInput as Input, AntModal as Modal, Button, Space, Tag, formatLocalizedDateTime } from '@radish/ui';
import { CONSOLE_PERMISSIONS } from '@/constants/permissions';
import { usePermission } from '@/hooks/usePermission';
import type { OidcClient } from '@/types/oidc';
import type { ApplicationSecretDisclosure } from './ApplicationSecretResult';

type Operation =
  | { kind: 'enable' | 'disable' | 'issue' }
  | { kind: 'rotate' | 'revoke'; key: IntegrationApiKeyCredentialVo };

interface Props {
  application: OidcClient;
  onClose: () => void;
  onDisclose: (disclosure: ApplicationSecretDisclosure) => void;
}

export const ApplicationIntegrationKeys = ({ application, onClose, onDisclose }: Props) => {
  const { t, i18n } = useTranslation();
  const language = i18n.resolvedLanguage ?? i18n.language;
  const fieldId = useId();
  const canView = usePermission(CONSOLE_PERMISSIONS.integrationApiKeysView);
  const canManage = usePermission(CONSOLE_PERMISSIONS.integrationApiKeysManagePolicy);
  const canIssue = usePermission(CONSOLE_PERMISSIONS.integrationApiKeysIssue);
  const canRevoke = usePermission(CONSOLE_PERMISSIONS.integrationApiKeysRevoke);
  const [policy, setPolicy] = useState<IntegrationApiKeyPolicyVo>();
  const [requestVersion, setRequestVersion] = useState(0);
  const [readFailed, setReadFailed] = useState(false);
  const [error, setError] = useState<string>();
  const [operation, setOperation] = useState<Operation>();
  const [reason, setReason] = useState('');
  const [validDays, setValidDays] = useState('90');
  const [overlap, setOverlap] = useState('10');
  const [working, setWorking] = useState(false);
  const generation = useRef(0);
  const pending = useRef(false);
  const applicationId = application.id;

  useEffect(() => {
    if (!canView) return;
    const version = ++generation.current;
    void integrationApiKeyApi.getPolicy(applicationId).then(value => {
      if (generation.current === version) setPolicy(value);
    }).catch(() => {
      if (generation.current === version) setReadFailed(true);
    });
    return () => { generation.current = version + 1; };
  }, [applicationId, canView, requestVersion]);

  const refresh = () => {
    setPolicy(undefined);
    setReadFailed(false);
    setRequestVersion(value => value + 1);
  };

  const openOperation = (request: Operation) => {
    setError(undefined);
    setReason('');
    setValidDays('90');
    setOverlap('10');
    setOperation(request);
  };

  const needsExpiry = operation?.kind === 'issue' || operation?.kind === 'rotate';
  const validDuration = !needsExpiry || Number.isInteger(Number(validDays)) &&
    Number(validDays) >= 1 && Number(validDays) <= 365;
  const validOverlap = operation?.kind !== 'rotate' || overlap.trim() !== '' &&
    Number.isInteger(Number(overlap)) && Number(overlap) >= 0 && Number(overlap) <= 60;
  const readyToIssue = Boolean(policy?.voAvailable && policy.voApplicationEligible && policy.voEnabled);
  const submit = async () => {
    if (!operation || !policy || !canView || !reason.trim() || !validDuration || !validOverlap || pending.current) return;
    const version = generation.current;
    const operationKind = operation.kind;
    pending.current = true;
    setWorking(true);
    try {
      let issued;
      switch (operationKind) {
        case 'enable':
        case 'disable':
          if (!canManage || operationKind === 'enable' && !(policy.voAvailable && policy.voApplicationEligible)) return;
          await integrationApiKeyApi.setPolicy(applicationId, {
            enabled: operationKind === 'enable', expectedRevision: policy.voRevision, reason: reason.trim(),
          });
          break;
        case 'issue':
        case 'rotate': {
          if (!canIssue || !readyToIssue) return;
          const request = { validDays: Number(validDays), expectedPolicyRevision: policy.voRevision, reason: reason.trim() };
          issued = operation.kind === 'rotate'
            ? await integrationApiKeyApi.rotate(applicationId, operation.key.voKeyId, {
              ...request, expectedRevision: operation.key.voRevision, overlapMinutes: Number(overlap),
            })
            : await integrationApiKeyApi.issue(applicationId, request);
          break;
        }
        case 'revoke':
          if (!canRevoke || !('key' in operation)) return;
          await integrationApiKeyApi.revoke(applicationId, operation.key.voKeyId, {
            expectedRevision: operation.key.voRevision, reason: reason.trim(),
          });
          break;
      }
      if (generation.current !== version) return;
      setOperation(undefined);
      setReason('');
      if (issued) onDisclose({
        operation: operationKind === 'rotate' ? 'rotate' : 'create',
        credential: 'api-key',
        result: { clientId: issued.voKey.voKeyId, clientSecret: issued.voSecret, message: '' },
      });
      refresh();
    } catch (failure) {
      if (generation.current !== version) return;
      setOperation(undefined);
      setReason('');
      setError(failure instanceof Error ? failure.message : t('applications.apiKeys.failed'));
      refresh();
    } finally {
      pending.current = false;
      if (generation.current === version) setWorking(false);
    }
  };

  if (!canView) return null;
  return (
    <>
      <Modal open width={760} title={t('applications.apiKeys.title', { application: application.clientId })}
        onCancel={onClose} footer={null} closable={!working} maskClosable={!working} keyboard={!working}>
        {!policy && !readFailed && <p role="status">{t('applications.apiKeys.loading')}</p>}
        {readFailed && <Space wrap><span role="alert">{t('applications.apiKeys.loadFailed')}</span>
          <Button onClick={refresh}>{t('applications.action.refresh')}</Button></Space>}
        {error && <p role="alert">{error}</p>}
        {policy && (
          <>
            <Space wrap>
              <code>{policy.voScope}</code>
              <Tag>{t(policy.voEnabled ? 'applications.status.enabled' : 'applications.status.disabled')}</Tag>
              <span>{t('applications.apiKeys.rate', { count: policy.voRequestsPerMinute })}</span>
              {canManage && (
                <Button disabled={working || !policy.voEnabled && !(policy.voAvailable && policy.voApplicationEligible)}
                  onClick={() => openOperation({ kind: policy.voEnabled ? 'disable' : 'enable' })}>
                  {t(policy.voEnabled ? 'applications.apiKeys.disable' : 'applications.apiKeys.enable')}
                </Button>
              )}
              {canIssue && readyToIssue && <Button onClick={() => openOperation({ kind: 'issue' })}>
                {t('applications.apiKeys.issue')}
              </Button>}
            </Space>
            {!policy.voAvailable && <p>{t('applications.apiKeys.unavailable')}</p>}
            {!policy.voApplicationEligible && <p>{t('applications.apiKeys.ineligible')}</p>}
            {policy.voKeys.length === 0 && <p>{t('applications.apiKeys.empty')}</p>}
            {policy.voKeys.length > 0 && (
              <ul>
                {policy.voKeys.map(key => (
                  <li key={key.voKeyId}>
                    <Space wrap>
                      <code>{key.voKeyId}</code>
                      <Tag>{t(`applications.apiKeys.state.${key.voState}`)}</Tag>
                      {t('applications.apiKeys.expiry', {
                        time: formatLocalizedDateTime(key.voRetiresAtUtc ?? key.voExpiresAtUtc, language),
                      })}
                      {canIssue && readyToIssue && key.voState === 'Active' && (
                        <Button size="small" onClick={() => openOperation({ kind: 'rotate', key })}>
                          {t('applications.apiKeys.rotate')}
                        </Button>
                      )}
                      {canRevoke && key.voState !== 'Revoked' && (
                        <Button size="small" variant="danger" onClick={() => openOperation({ kind: 'revoke', key })}>
                          {t('applications.apiKeys.revoke')}
                        </Button>
                      )}
                    </Space>
                  </li>
                ))}
              </ul>
            )}
            {policy.voAudit.length > 0 && (
              <details>
                <summary>{t('applications.apiKeys.audit')}</summary>
                <ul>{policy.voAudit.map(event => (
                  <li key={event.voId}>
                    {formatLocalizedDateTime(event.voOccurredAtUtc, language)} · {t(`applications.apiKeys.audit.${event.voAction}`)}
                    {' · '}{event.voOperatorId}{event.voKeyId && ` · ${event.voKeyId}`}
                    {event.voReplacementKeyId && ` → ${event.voReplacementKeyId}`}{' · '}{event.voReason}
                  </li>
                ))}</ul>
              </details>
            )}
          </>
        )}
      </Modal>
      <Modal open={Boolean(operation)} title={operation ? t(`applications.apiKeys.${operation.kind}`) : undefined}
        onCancel={() => { if (!pending.current) setOperation(undefined); }} onOk={submit}
        confirmLoading={working} okButtonProps={{ disabled: !reason.trim() || !validDuration || !validOverlap }}>
        {operation?.kind === 'disable' && <p>{t('applications.apiKeys.disableEffect')}</p>}
        {operation && 'key' in operation && <p><code>{operation.key.voKeyId}</code></p>}
        {needsExpiry && (
          <div><label htmlFor={`${fieldId}-days`}>{t('applications.apiKeys.validDays')}</label>
            <Input id={`${fieldId}-days`} type="number" min="1" max="365" value={validDays}
              onChange={event => setValidDays(event.target.value)} /></div>
        )}
        {operation?.kind === 'rotate' && (
          <div><label htmlFor={`${fieldId}-overlap`}>{t('applications.apiKeys.overlap')}</label>
            <Input id={`${fieldId}-overlap`} type="number" min="0" max="60" value={overlap}
              onChange={event => setOverlap(event.target.value)} /></div>
        )}
        <label htmlFor={`${fieldId}-reason`}>{t('applications.apiKeys.reason')}</label>
        <Input.TextArea id={`${fieldId}-reason`} maxLength={500} value={reason} disabled={working}
          onChange={event => setReason(event.target.value)} />
      </Modal>
    </>
  );
};
