import { useEffect, useId, useRef, useState } from 'react';
import { useTranslation } from 'react-i18next';
import { AntInput as Input, AntModal as Modal, Button, Space, Tag, formatLocalizedDateTime } from '@radish/ui';
import {
  changeCommunityBadgeGrant,
  FIRST_PUBLIC_ACCEPTED_ANSWER_BADGE,
  FIRST_PUBLIC_TOPIC_BADGE,
  FIRST_PUBLIC_WIKI_CONTRIBUTION_BADGE,
  getAdminCommunityBadgeRule,
  getAdminCommunityBadges,
  setAdminCommunityBadgeRule,
  type CommunityBadgeActionVo,
  type CommunityBadgeAdminVo,
  type CommunityBadgeRuleVo,
} from '@radish/http';
import { CONSOLE_PERMISSIONS } from '@/constants/permissions';
import { usePermission } from '@/hooks/usePermission';
import { useUser } from '@/hooks/useUser';

interface Props {
  userId: string;
  tenantId: string;
}

const badgeDefinitions = [
  { key: FIRST_PUBLIC_TOPIC_BADGE, title: 'users.badges.firstTopic' },
  { key: FIRST_PUBLIC_ACCEPTED_ANSWER_BADGE, title: 'users.badges.firstAcceptedAnswer' },
  { key: FIRST_PUBLIC_WIKI_CONTRIBUTION_BADGE, title: 'users.badges.firstWikiContribution' },
] as const;

export const UserCommunityBadges = ({ userId, tenantId }: Props) => {
  const { t } = useTranslation();
  const { user: operator } = useUser();
  const canView = usePermission(CONSOLE_PERMISSIONS.communityBadgesView) && operator?.voTenantId === tenantId;
  const canGrant = usePermission(CONSOLE_PERMISSIONS.communityBadgesGrant) && canView;
  const canManage = usePermission(CONSOLE_PERMISSIONS.communityBadgesRules) && operator?.voTenantId === '0';

  if (!canView && !canManage) return null;
  return (
    <section className="admin-feature-card">
      <h3>{t('users.badges.title')}</h3>
      <Space direction="vertical" size="middle">
        {badgeDefinitions.map(({ key, title }) => (
          <UserCommunityBadge key={`${userId}:${key}:${canView}:${canGrant}:${canManage}`}
            userId={userId} badgeKey={key} title={t(title)} canView={canView} canGrant={canGrant} canManage={canManage} />
        ))}
      </Space>
    </section>
  );
};

interface BadgeProps {
  userId: string;
  badgeKey: string;
  title: string;
  canView: boolean;
  canGrant: boolean;
  canManage: boolean;
}

const UserCommunityBadge = ({ userId, badgeKey, title, canView, canGrant, canManage }: BadgeProps) => {
  const { t, i18n } = useTranslation();
  const titleId = useId();
  const reasonId = useId();
  const language = i18n.resolvedLanguage ?? i18n.language;
  const [info, setInfo] = useState<CommunityBadgeAdminVo>();
  const [rule, setRule] = useState<CommunityBadgeRuleVo>();
  const [failed, setFailed] = useState(false);
  const [mutationError, setMutationError] = useState<string>();
  const [requestVersion, setRequestVersion] = useState(0);
  const [command, setCommand] = useState<'grant' | 'revoke' | 'enable' | 'disable'>();
  const [reason, setReason] = useState('');
  const [saving, setSaving] = useState(false);
  const pending = useRef(false);
  const generation = useRef(0);

  useEffect(() => {
    const version = ++generation.current;
    const onError = () => { if (version === generation.current) setFailed(true); };
    if (canView) void getAdminCommunityBadges(userId, badgeKey).then(value => {
      if (version === generation.current) setInfo(value);
    }).catch(onError);
    if (canManage) void getAdminCommunityBadgeRule(badgeKey).then(value => {
      if (version === generation.current) setRule(value);
    }).catch(onError);
    return () => { generation.current = version + 1; };
  }, [badgeKey, canManage, canView, requestVersion, userId]);

  const reload = () => {
    setInfo(undefined);
    setRule(undefined);
    setFailed(false);
    setRequestVersion(value => value + 1);
  };

  const submit = async () => {
    if (!command || !reason.trim() || pending.current) return;
    const isRule = command === 'enable' || command === 'disable';
    if (isRule ? !canManage || !rule : !canGrant || !info) return;
    const version = generation.current;
    pending.current = true;
    setSaving(true);
    setMutationError(undefined);
    try {
      if (isRule && rule)
        await setAdminCommunityBadgeRule(rule, reason.trim());
      else if (info)
        await changeCommunityBadgeGrant(userId, info.voGrant, command === 'grant', reason.trim(), badgeKey);
      if (version === generation.current) {
        setCommand(undefined);
        setReason('');
        reload();
      }
    } catch (error) {
      if (version === generation.current) {
        setMutationError(error instanceof Error ? error.message : t('users.badges.failed'));
        setCommand(undefined);
        setReason('');
        reload();
      }
    } finally {
      pending.current = false;
      if (version === generation.current) setSaving(false);
    }
  };

  const showHistory = (actions: CommunityBadgeActionVo[]) => actions.length > 0 && (
    <ul>
      {actions.map(action => (
        <li key={`${action.voBadgeKey}:${action.voRevision}`}>
          {formatLocalizedDateTime(action.voOccurredAtUtc, language)} · {t(`users.badges.history.${action.voActionType}`)}
          {action.voOperatorId !== '0' && ` · ${action.voOperatorId}`}
          {action.voReason && ` · ${action.voReason}`}
        </li>
      ))}
    </ul>
  );

  return (
    <section aria-labelledby={titleId}>
      <h4 id={titleId}>{title}</h4>
      {failed && <Space wrap><span role="alert">{t('users.badges.loadFailed')}</span><Button onClick={reload}>{t('users.badges.retry')}</Button></Space>}
      {mutationError && <p role="alert">{mutationError}</p>}
      {!failed && ((canView && !info) || (canManage && !rule)) && <p role="status">{t('users.badges.loading')}</p>}
      {canView && info && (
        <>
          <Space wrap>
            <Tag>{t(info.voGrant ? info.voGrant.voIsRevoked ? 'users.badges.revoked' : 'users.badges.awarded' : 'users.badges.none')}</Tag>
            {canGrant && <Button disabled={saving} onClick={() => setCommand(info.voGrant && !info.voGrant.voIsRevoked ? 'revoke' : 'grant')}>
              {t(info.voGrant && !info.voGrant.voIsRevoked ? 'users.badges.revoke' : 'users.badges.grant')}
            </Button>}
          </Space>
          {showHistory(info.voActions)}
        </>
      )}
      {canManage && rule && (
        <div>
          <Space wrap>
            <strong>{t('users.badges.rule')}</strong>
            <Tag>{t(rule.voIsEnabled ? 'users.common.enabled' : 'users.common.disabled')}</Tag>
            <Button disabled={saving} onClick={() => setCommand(rule.voIsEnabled ? 'disable' : 'enable')}>
              {t(rule.voIsEnabled ? 'users.badges.disable' : 'users.badges.enable')}
            </Button>
          </Space>
          {showHistory(rule.voActions)}
        </div>
      )}
      <Modal open={!!command} title={command ? `${t(`users.badges.${command}`)} · ${title}` : undefined}
        onOk={submit} confirmLoading={saving} okButtonProps={{ disabled: !reason.trim() }}
        onCancel={() => { if (!pending.current) { setCommand(undefined); setReason(''); } }}>
        <label htmlFor={reasonId}>{t('users.badges.reason')}</label>
        <Input.TextArea id={reasonId} value={reason} maxLength={500} disabled={saving}
          onChange={event => setReason(event.target.value)} />
      </Modal>
    </section>
  );
};
