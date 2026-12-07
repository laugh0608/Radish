import { useEffect, useId, useRef, useState } from 'react';
import { useTranslation } from 'react-i18next';
import {
  ApiResponseError,
  FIRST_PUBLIC_ACCEPTED_ANSWER_BADGE,
  FIRST_PUBLIC_TOPIC_BADGE,
  FIRST_PUBLIC_WIKI_CONTRIBUTION_BADGE,
  getMyCommunityBadges,
  setCommunityBadgeVisibility,
  type CommunityBadgeVo,
  type PublicCommunityBadgeVo,
} from '@radish/http';
import { Icon } from '@radish/ui/icon';
import { formatDateTimeByTimeZone } from '@/utils/dateTime';
import { buildPublicForumPath } from '../forumRouteState';
import { buildPublicDocsPath } from '../docsRouteState';
import styles from './CommunityBadgesSection.module.css';

const badgeTitles: Record<string, string> = {
  [FIRST_PUBLIC_TOPIC_BADGE]: 'profile.badges.firstTopic',
  [FIRST_PUBLIC_ACCEPTED_ANSWER_BADGE]: 'profile.badges.firstAcceptedAnswer',
  [FIRST_PUBLIC_WIKI_CONTRIBUTION_BADGE]: 'profile.badges.firstWikiContribution',
};

interface Props {
  ownProfile: boolean;
  publicBadges: readonly PublicCommunityBadgeVo[];
  timeZone: string;
}

export const CommunityBadgesSection = ({ ownProfile, publicBadges, timeZone }: Props) => {
  const { t } = useTranslation();
  const headingId = useId();
  const [mine, setMine] = useState<CommunityBadgeVo[]>();
  const [readError, setReadError] = useState(false);
  const [saveError, setSaveError] = useState(false);
  const [loadVersion, setLoadVersion] = useState(0);
  const [saving, setSaving] = useState(false);
  const pending = useRef(false);
  const loadGeneration = useRef(0);

  useEffect(() => {
    if (!ownProfile) return;
    const version = ++loadGeneration.current;
    void getMyCommunityBadges().then(data => {
      if (version === loadGeneration.current) setMine(data);
    }).catch(() => {
      if (version === loadGeneration.current) setReadError(true);
    });
    return () => { loadGeneration.current = version + 1; };
  }, [ownProfile, loadVersion]);

  const reload = () => {
    setMine(undefined);
    setReadError(false);
    setLoadVersion(value => value + 1);
  };

  const update = async (badge: CommunityBadgeVo, isPublic: boolean) => {
    if (!ownProfile || pending.current) return;
    const version = loadGeneration.current;
    pending.current = true;
    setSaving(true);
    setSaveError(false);
    try {
      const updated = await setCommunityBadgeVisibility(badge, isPublic);
      if (version === loadGeneration.current)
        setMine(current => current?.map(item => item.voBadgeKey === updated.voBadgeKey ? updated : item));
    } catch (error) {
      if (version === loadGeneration.current) {
        if (error instanceof ApiResponseError && [409, 404].includes(error.statusCode ?? error.httpStatus ?? 0))
          reload();
        setSaveError(true);
      }
    } finally {
      pending.current = false;
      if (version === loadGeneration.current) setSaving(false);
    }
  };

  if (!ownProfile && publicBadges.length === 0) return null;
  const list = ownProfile ? mine ?? [] : publicBadges;

  return (
    <section className={styles.section} aria-labelledby={headingId} aria-busy={ownProfile && !mine && !readError}>
      <h2 id={headingId}>{t(ownProfile ? 'profile.badges.mine' : 'profile.badges.public')}</h2>
      {ownProfile && !mine && !readError && <p role="status">{t('profile.badges.loading')}</p>}
      {readError && (
        <p role="alert">{t('profile.badges.loadFailed')} <button type="button" onClick={reload}>{t('profile.badges.retry')}</button></p>
      )}
      {saveError && <p role="alert">{t('profile.badges.saveFailed')}</p>}
      {mine?.length === 0 && <p>{t('profile.badges.empty')}</p>}
      {list.length > 0 && (
        <ul className={styles.list}>
          {list.map(badge => {
            const sourceId = badge.voSourcePostPublicId;
            const answerId = badge.voSourceAnswerPublicId ?? undefined;
            const wikiSlug = badge.voSourceWikiSlug;
            const personal = 'voIsPublic' in badge ? badge as CommunityBadgeVo : null;
            const title = t(badgeTitles[badge.voBadgeKey] ?? 'profile.badges.contribution');
            const titleId = `${headingId}-${badge.voBadgeKey}`;
            return (
              <li key={badge.voBadgeKey} className={styles.badge}>
                <Icon icon="mdi:medal-outline" size={25} />
                <div className={styles.details}>
                  <strong id={titleId}>{title}</strong>
                  <time dateTime={badge.voGrantedAtUtc}>{formatDateTimeByTimeZone(badge.voGrantedAtUtc, timeZone)}</time>
                  {sourceId && <a href={buildPublicForumPath({
                    kind: 'detail', postId: sourceId, postPublicId: sourceId, answerPublicId: answerId,
                  })}>
                    {t(answerId ? 'profile.badges.answerSource' : 'profile.badges.source')}
                  </a>}
                  {wikiSlug && <a href={buildPublicDocsPath({ kind: 'detail', slug: wikiSlug })}>
                    {t('profile.badges.wikiSource')}
                  </a>}
                </div>
                {personal && (
                  <label className={styles.visibility}>
                    <input type="checkbox" checked={personal.voIsPublic} disabled={saving} aria-describedby={titleId}
                      onChange={event => void update(personal, event.target.checked)} />
                    {t('profile.badges.show')}
                  </label>
                )}
              </li>
            );
          })}
        </ul>
      )}
    </section>
  );
};
