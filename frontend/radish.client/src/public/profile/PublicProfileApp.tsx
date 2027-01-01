import { useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState, type MouseEvent } from 'react';
import { useTranslation } from 'react-i18next';
import { isApiResponseNotFoundError } from '@radish/http';
import { Icon } from '@radish/ui/icon';
import { followUser, getFollowStatus, unfollowUser } from '@/api/userFollow';
import { getOrCreateDirectConversation } from '@/api/chat';
import { blockUser, unblockUser } from '@/api/userBlock';
import {
  getPublicProfile,
  getPublicUserComments,
  getPublicUserPosts,
  getPublicUserStats,
  type PublicUserComment,
  type PublicUserPost,
  type PublicUserProfile,
  type PublicUserStats,
} from '@/api/user';
import { DEFAULT_TIME_ZONE, formatDateTimeByTimeZone, getBrowserTimeZoneId } from '@/utils/dateTime';
import { redirectToLogin } from '@/services/auth';
import {
  completeUserInteractionOperation,
  getStableUserInteractionOperationKey,
  publishUserInteractionChanged,
  subscribeUserInteractionChanged,
} from '@/services/userInteractionSync';
import {
  buildPublicProfileFollowReturnPath,
  buildPublicProfileMessageReturnPath,
} from '@/services/authReturnPath';
import { useAuthStore } from '@/stores/authStore';
import { useUserStore } from '@/stores/userStore';
import { log } from '@/utils/logger';
import { buildMessagesPath } from '@/messages/messagesRouteState';
import { normalizeEntityId } from '@/types/chat';
import { resolveMediaUrl } from '@/utils/media';
import { resolveVisibleUserDisplayName, resolveVisibleUserHandle } from '@/utils/userIdentityDisplay';
import { buildPublicLeaderboardPath, createDefaultPublicLeaderboardRoute } from '../leaderboardRouteState';
import { buildPublicProfilePath, type PublicProfileRoute, type PublicProfileTab } from '../profileRouteState';
import { buildPublicForumPath } from '../forumRouteState';
import {
  getPublicDetailBackLabelKey,
  type PublicDetailBackMode,
} from '../publicRouteNavigation';
import {
  buildProfilePageStructuredData,
} from '../publicStructuredData';
import { buildLocalizedPublicRouteHead, buildPublicShareUrl } from '../publicHead';
import { usePublicHeadSnapshot } from '../publicHeadLifecycleContext';
import { isCurrentProfileHeadSource } from '../publicHeadSourceIdentity';
import { PublicShellHeader } from '../components/PublicShellHeader';
import { usePublicShareLink } from '../hooks/usePublicShareLink';
import {
  resolvePublicProfileCommentForumTarget,
  resolvePublicProfilePostForumTarget,
  resolvePublicProfileRouteIdentifier,
} from './publicProfileNavigation';
import { createProfileRelationship, emptyRelationship, isInteractionUnavailable } from './profileRelationship';
import { PublicPetCard } from './PublicPetCard';
import { CommunityBadgesSection } from './CommunityBadgesSection';
import { WebStateSlot, type WebStateSlotAction } from '@/components/web-shell';
import { UserAdornment } from '@/components/UserAdornment';
import styles from './PublicProfileApp.module.css';

interface PublicProfileAppProps {
  route: PublicProfileRoute;
  backAction?: {
    mode: PublicDetailBackMode;
    href?: string;
    onBack: () => void;
  } | null;
  onNavigate: (route: PublicProfileRoute, options?: { replace?: boolean; preserveSourceState?: boolean }) => void;
  onNavigateToDiscover?: () => void;
  onNavigateToForumList: () => void;
  onNavigateToForumPost: (postId: string, commentId?: string) => void;
}

type PublicStatusTone = 'loading' | 'empty' | 'error' | 'notFound';

interface ProfileGuideFocusDefinition {
  labelKey: string;
  valueKey: string;
}

const profileGuideFocusItems: ProfileGuideFocusDefinition[] = [
  {
    labelKey: 'profile.public.readingGuide.focusProfileLabel',
    valueKey: 'profile.public.readingGuide.focusProfileValue',
  },
  {
    labelKey: 'profile.public.readingGuide.focusContentLabel',
    valueKey: 'profile.public.readingGuide.focusContentValue',
  },
  {
    labelKey: 'profile.public.readingGuide.focusBoundaryLabel',
    valueKey: 'profile.public.readingGuide.focusBoundaryValue',
  },
];

const profileGuideBoundaryItems = [
  'profile.public.readingGuide.boundaryItemEdit',
  'profile.public.readingGuide.boundaryItemHistory',
  'profile.public.readingGuide.boundaryItemWorkspace',
] as const;

function buildProfileForumTargetHref(postId: string, commentId?: string): string {
  return buildPublicForumPath(commentId
    ? { kind: 'detail', postId, commentId }
    : { kind: 'detail', postId });
}

function shouldHandleProfileLinkInternally(event: MouseEvent<HTMLAnchorElement>): boolean {
  return !event.defaultPrevented
    && event.button === 0
    && !event.metaKey
    && !event.ctrlKey
    && !event.shiftKey
    && !event.altKey;
}

interface PublicStatusCardProps {
  tone: PublicStatusTone;
  title: string;
  description: string;
  primaryAction?: {
    label: string;
    href?: string;
    onClick: () => void;
  };
  secondaryAction?: {
    label: string;
    href?: string;
    onClick: () => void;
  };
}

function PublicStatusCard({
  tone,
  title,
  description,
  primaryAction,
  secondaryAction
}: PublicStatusCardProps) {
  const resolvedIcon = tone === 'loading'
    ? 'mdi:progress-clock'
    : tone === 'empty'
      ? 'mdi:text-box-search-outline'
      : tone === 'notFound'
        ? 'mdi:account-search-outline'
        : 'mdi:alert-circle-outline';
  const actions: WebStateSlotAction[] = [];

  if (primaryAction) {
    actions.push({
      label: primaryAction.label,
      href: primaryAction.href,
      kind: 'primary',
      onClick: primaryAction.href
        ? (event) => {
          if (!shouldHandleProfileLinkInternally(event as MouseEvent<HTMLAnchorElement>)) {
            return;
          }

          event.preventDefault();
          primaryAction.onClick();
        }
        : () => primaryAction.onClick(),
    });
  }

  if (secondaryAction) {
    actions.push({
      label: secondaryAction.label,
      href: secondaryAction.href,
      kind: 'secondary',
      onClick: secondaryAction.href
        ? (event) => {
          if (!shouldHandleProfileLinkInternally(event as MouseEvent<HTMLAnchorElement>)) {
            return;
          }

          event.preventDefault();
          secondaryAction.onClick();
        }
        : () => secondaryAction.onClick(),
    });
  }

  return (
    <WebStateSlot
      tone={tone}
      title={title}
      description={description}
      icon={resolvedIcon}
      actions={actions}
    />
  );
}

function buildAvatarText(name: string): string {
  const source = name.trim();
  if (!source) {
    return '?';
  }

  return source.charAt(0).toUpperCase();
}

function buildAvatarStyle(seed: string) {
  let hash = 0;
  for (let index = 0; index < seed.length; index += 1) {
    hash = seed.charCodeAt(index) + ((hash << 5) - hash);
  }

  const hue = Math.abs(hash) % 360;
  return {
    backgroundColor: `hsl(${hue} 80% 92%)`,
    color: `hsl(${hue} 45% 30%)`
  };
}

function buildExcerpt(post: PublicUserPost): string {
  const summary = post.voSummary?.trim();
  if (summary) {
    return summary;
  }

  const content = post.voContent?.replace(/\s+/g, ' ').trim() ?? '';
  if (!content) {
    return '';
  }

  return content.length > 120 ? `${content.slice(0, 120)}...` : content;
}

export const PublicProfileApp = ({
  route,
  backAction,
  onNavigate,
  onNavigateToDiscover,
  onNavigateToForumList,
  onNavigateToForumPost
}: PublicProfileAppProps) => {
  const { t } = useTranslation();
  const pageRef = useRef<HTMLDivElement>(null);
  const profileRequestIdRef = useRef(0);
  const statsRequestIdRef = useRef(0);
  const contentRequestIdRef = useRef(0);
  const messageRequestIdRef = useRef(0);
  const messageIntentHandledRef = useRef<string | null>(null);
  const displayTimeZone = useMemo(() => getBrowserTimeZoneId(DEFAULT_TIME_ZONE), []);
  const authAuthenticated = useAuthStore((state) => state.isAuthenticated);
  const currentUserId = useUserStore((state) => state.userId);
  const tenantId = useUserStore((state) => state.tenantId);
  const loggedIn = authAuthenticated && currentUserId.trim().length > 0;
  const [loadedProfile, setProfile] = useState<PublicUserProfile | null>(null);
  // 路由先于资料请求切换。不能用上一位用户的公开 ID 重写新地址或发起关系操作。
  const profile = loadedProfile && isCurrentProfileHeadSource(route, loadedProfile) ? loadedProfile : null;
  const [stats, setStats] = useState<PublicUserStats | null>(null);
  const [loadingProfile, setLoadingProfile] = useState(true);
  const [profileError, setProfileError] = useState<string | null>(null);
  const [profileNotFound, setProfileNotFound] = useState(false);
  const [loadingStats, setLoadingStats] = useState(false);
  const [statsError, setStatsError] = useState<string | null>(null);
  const [posts, setPosts] = useState<PublicUserPost[]>([]);
  const [comments, setComments] = useState<PublicUserComment[]>([]);
  const [loadingContent, setLoadingContent] = useState(true);
  const [contentError, setContentError] = useState<string | null>(null);
  const [totalPages, setTotalPages] = useState(1);
  const [profileReloadToken, setProfileReloadToken] = useState(0);
  const [statsReloadToken, setStatsReloadToken] = useState(0);
  const [contentReloadToken, setContentReloadToken] = useState(0);
  const [messageLoading, setMessageLoading] = useState(false);
  const [messageError, setMessageError] = useState<string | null>(null);
  const invalidateMessage = useCallback(() => {
    messageRequestIdRef.current++;
  }, []);
  const [relationship, setRelationship] = useState(emptyRelationship);
  const [requests] = useState(() => createProfileRelationship(setRelationship, (kind, message) => {
    if (kind === 'read') log.warn('PublicProfileApp', '加载公开主页关注状态失败', message);
    if (kind === 'follow') log.warn('PublicProfileApp', '更新公开主页关注状态失败', message);
    if (kind === 'block') log.warn('PublicProfileApp', '更新用户屏蔽关系失败', message);
  }, () => {
    invalidateMessage();
    setMessageLoading(false);
    setMessageError(null);
  }));
  const {
    status: followStatus,
    loading: followLoading,
    error: followError,
    action: relationshipAction,
    pending: relationshipPending,
  } = relationship;

  useEffect(() => {
    pageRef.current?.scrollTo({ top: 0, behavior: 'auto' });
  }, [route.page, route.tab, route.userId]);

  useEffect(() => {
    messageIntentHandledRef.current = null;
    setMessageError(null);
  }, [route.userId, currentUserId, tenantId]);

  useEffect(() => {
    if (!relationshipAction) {
      return;
    }

    const handleKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Escape' && !relationshipPending) {
        requests.select(null);
      }
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [relationshipAction, relationshipPending, requests]);

  useEffect(() => {
    const requestId = ++profileRequestIdRef.current;
    statsRequestIdRef.current += 1;

    const loadProfile = async () => {
      setLoadingProfile(true);
      setProfileError(null);
      setProfileNotFound(false);
      setProfile(null);
      setStats(null);
      setStatsError(null);
      setLoadingStats(false);

      try {
        const profileResult = await getPublicProfile(route.userId);

        if (requestId !== profileRequestIdRef.current) {
          return;
        }

        setProfile(profileResult);
        setLoadingStats(true);
      } catch (error) {
        if (requestId !== profileRequestIdRef.current) {
          return;
        }

        const message = error instanceof Error ? error.message : String(error);
        setProfile(null);
        setProfileNotFound(isApiResponseNotFoundError(error));
        setProfileError(message);
      } finally {
        if (requestId === profileRequestIdRef.current) {
          setLoadingProfile(false);
        }
      }
    };

    void loadProfile();
  }, [profileReloadToken, route.userId]);

  const profileRouteIdentifier = useMemo(
    () => resolvePublicProfileRouteIdentifier(profile, route.userId),
    [profile, route.userId]
  );

  useEffect(() => {
    const requestId = ++statsRequestIdRef.current;

    if (!profile) {
      setStats(null);
      setStatsError(null);
      setLoadingStats(false);
      return;
    }

    const loadStats = async () => {
      setLoadingStats(true);
      setStatsError(null);
      setStats(null);

      try {
        const result = await getPublicUserStats(profileRouteIdentifier);
        if (requestId !== statsRequestIdRef.current) {
          return;
        }

        setStats(result);
      } catch (error) {
        if (requestId !== statsRequestIdRef.current) {
          return;
        }

        const message = error instanceof Error ? error.message : String(error);
        setStats(null);
        setStatsError(message);
        log.warn('PublicProfileApp', '加载公开主页统计失败', error);
      } finally {
        if (requestId === statsRequestIdRef.current) {
          setLoadingStats(false);
        }
      }
    };

    void loadStats();
  }, [profile, profileRouteIdentifier, statsReloadToken]);

  useEffect(() => {
    if (!profile || profileRouteIdentifier === route.userId) {
      return;
    }

    onNavigate({
      kind: 'detail',
      userId: profileRouteIdentifier,
      tab: route.tab,
      page: route.page,
      intent: route.intent,
    }, { replace: true, preserveSourceState: true });
  }, [onNavigate, profile, profileRouteIdentifier, route.intent, route.page, route.tab, route.userId]);

  const isOwnProfile = Boolean(profile && loggedIn && String(profile.voUserId) === currentUserId);

  useLayoutEffect(() => {
    void requests.attach(profile && loggedIn && !isOwnProfile ? () => getFollowStatus(profile.voUserId, t) : null);
    const refresh = () => void requests.refresh();
    const restore = (event: PageTransitionEvent) => {
      if (event.persisted) refresh();
    };
    const unsubscribe = subscribeUserInteractionChanged(refresh);
    window.addEventListener('pageshow', restore);
    return () => {
      invalidateMessage();
      requests.detach();
      unsubscribe();
      window.removeEventListener('pageshow', restore);
    };
  }, [currentUserId, tenantId, profile, loggedIn, isOwnProfile, requests, invalidateMessage, t]);

  useEffect(() => {
    const requestId = ++contentRequestIdRef.current;

    const loadContent = async () => {
      if (!profile) {
        setPosts([]);
        setComments([]);
        setTotalPages(1);
        setLoadingContent(false);
        return;
      }

      setLoadingContent(true);
      setContentError(null);

      try {
        if (route.tab === 'posts') {
          const pageModel = await getPublicUserPosts(profileRouteIdentifier, route.page, 10);
          if (requestId !== contentRequestIdRef.current) {
            return;
          }

          const nextTotalPages = Math.max(pageModel.pageCount || 1, 1);
          if (route.page > nextTotalPages) {
            onNavigate({
              kind: 'detail',
              userId: profileRouteIdentifier,
              tab: route.tab,
              page: nextTotalPages
            }, { replace: true });
            return;
          }

          setPosts(pageModel.data ?? []);
          setComments([]);
          setTotalPages(nextTotalPages);
          return;
        }

        const pageModel = await getPublicUserComments(profileRouteIdentifier, route.page, 10);
        if (requestId !== contentRequestIdRef.current) {
          return;
        }

        const nextTotalPages = Math.max(pageModel.pageCount || 1, 1);
        if (route.page > nextTotalPages) {
          onNavigate({
            kind: 'detail',
            userId: profileRouteIdentifier,
            tab: route.tab,
            page: nextTotalPages
          }, { replace: true });
          return;
        }

        setComments(pageModel.data ?? []);
        setPosts([]);
        setTotalPages(nextTotalPages);
      } catch (error) {
        if (requestId !== contentRequestIdRef.current) {
          return;
        }

        const message = error instanceof Error ? error.message : String(error);
        setPosts([]);
        setComments([]);
        setTotalPages(1);
        setContentError(message);
      } finally {
        if (requestId === contentRequestIdRef.current) {
          setLoadingContent(false);
        }
      }
    };

    void loadContent();
  }, [contentReloadToken, onNavigate, profile, profileRouteIdentifier, route.page, route.tab]);

  const avatarUrl = useMemo(
    () => resolveMediaUrl(profile?.voAvatarThumbnailUrl || profile?.voAvatarUrl),
    [profile?.voAvatarThumbnailUrl, profile?.voAvatarUrl]
  );

  const publicHeadSnapshot = useMemo(() => {
    if (!profile) {
      return null;
    }

    const canonicalRoute: PublicProfileRoute = {
      kind: 'detail',
      userId: profileRouteIdentifier,
      tab: route.tab,
      page: route.page,
    };
    const canonicalPath = buildPublicProfilePath(canonicalRoute);
    const routeHead = buildLocalizedPublicRouteHead({ app: 'profile', route: canonicalRoute }, t);
    const visibleName = resolveVisibleUserDisplayName(
      profile,
      t('common.userFallback', { id: route.userId }),
    );
    const titleName = resolveVisibleUserHandle(profile, visibleName) || visibleName;
    const head = {
      ...routeHead,
      title: `${titleName} · ${t('profile.public.title')}`,
      description: routeHead.description,
      imageUrl: avatarUrl || undefined,
    };

    return {
      head,
      structuredData: buildProfilePageStructuredData({
        profile,
        stats,
        imageUrl: avatarUrl,
        canonicalPath,
      }),
    };
  }, [avatarUrl, profile, profileRouteIdentifier, route, stats, t]);
  usePublicHeadSnapshot(publicHeadSnapshot);

  const displayName = profile
    ? resolveVisibleUserDisplayName(profile, t('common.userFallback', { id: route.userId }))
    : t('common.userFallback', { id: route.userId });
  const displayHandle = profile ? resolveVisibleUserHandle(profile, displayName) : null;
  const backLabelKey = getPublicDetailBackLabelKey(backAction?.mode);
  const backLabel = backLabelKey
    ? t(backLabelKey)
    : t(onNavigateToDiscover ? 'public.shell.backToDiscover' : 'profile.public.backToForum');
  const handleBack = backAction?.onBack ?? onNavigateToDiscover ?? onNavigateToForumList;
  const backHref = backAction?.href
    ?? (onNavigateToDiscover
      ? '/discover'
      : buildPublicForumPath({ kind: 'list', categoryId: null, sortBy: 'newest', page: 1 }));
  const buildProfileShareUrl = useCallback(() => {
    return buildPublicShareUrl(buildPublicProfilePath({
      kind: 'detail',
      userId: profileRouteIdentifier,
      tab: route.tab,
      page: route.page,
    }));
  }, [profileRouteIdentifier, route.page, route.tab]);
  const { copyShareLink, shareBusy, shareState } = usePublicShareLink({
    buildShareUrl: buildProfileShareUrl,
  });
  const leaderboardHref = buildPublicLeaderboardPath(createDefaultPublicLeaderboardRoute());

  const handleStartMessage = useCallback(async () => {
    if (
      !profile
      || messageLoading
      || relationshipPending
      || isOwnProfile
      || (loggedIn && followStatus?.voCanDirectMessage !== true)
    ) {
      return;
    }

    if (!loggedIn) {
      const returnPath = buildPublicProfileMessageReturnPath(profileRouteIdentifier);
      if (returnPath) {
        redirectToLogin({ returnPath });
      } else {
        setMessageError(t('profile.public.messageInvalidTarget'));
      }
      return;
    }

    const request = ++messageRequestIdRef.current;
    setMessageLoading(true);
    setMessageError(null);
    try {
      const conversation = await getOrCreateDirectConversation(profile.voUserId);
      if (request !== messageRequestIdRef.current) return;
      const channelId = normalizeEntityId(conversation.voChannelId);
      if (!channelId) {
        throw new Error(t('profile.public.messageStartFailed'));
      }

      window.location.href = buildMessagesPath({ channelId });
    } catch (error) {
      if (request !== messageRequestIdRef.current) return;
      if (isInteractionUnavailable(error)) {
        await requests.refresh();
        return;
      }
      const message = error instanceof Error ? error.message : t('profile.public.messageStartFailed');
      setMessageError(message);
      log.warn('PublicProfileApp', '从公开个人页发起私聊失败', message);
    } finally {
      if (request === messageRequestIdRef.current) setMessageLoading(false);
    }
  }, [followStatus?.voCanDirectMessage, isOwnProfile, loggedIn, messageLoading, profile, profileRouteIdentifier, relationshipPending, requests, t]);

  useEffect(() => {
    if (route.intent !== 'message' || !profile || !loggedIn || isOwnProfile) {
      return;
    }

    const signature = `${profileRouteIdentifier}:${route.intent}`;
    if (messageIntentHandledRef.current === signature) {
      return;
    }

    messageIntentHandledRef.current = signature;
    void handleStartMessage();
  }, [handleStartMessage, isOwnProfile, loggedIn, profile, profileRouteIdentifier, route.intent]);

  const handleTabChange = (tab: PublicProfileTab) => {
    if (tab === route.tab && route.page === 1) {
      return;
    }

    onNavigate({
      kind: 'detail',
      userId: profileRouteIdentifier,
      tab,
      page: 1
    }, { replace: true });
  };

  const handleProfileRouteLinkClick = (
    event: MouseEvent<HTMLAnchorElement>,
    nextRoute: PublicProfileRoute
  ) => {
    if (!shouldHandleProfileLinkInternally(event)) {
      return;
    }

    event.preventDefault();
    onNavigate(nextRoute, { replace: true });
  };

  const handleToggleFollow = async () => {
    if (!profile || followLoading || isOwnProfile || (loggedIn && followStatus?.voCanFollow !== true)) {
      return;
    }

    if (!loggedIn) {
      redirectToLogin({ returnPath: buildPublicProfileFollowReturnPath(profileRouteIdentifier) });
      return;
    }

    const sourceUrl = window.location.href;
    await requests.toggleFollow(
      () => followStatus?.voIsFollowing
        ? unfollowUser(profile.voUserId, t)
        : followUser(profile.voUserId, t),
      () => {
        if (route.intent === 'follow' && window.location.href === sourceUrl) {
          onNavigate({
            kind: 'detail',
            userId: profileRouteIdentifier,
            tab: route.tab,
            page: route.page,
          }, { replace: true, preserveSourceState: true });
        }
      },
    );
  };

  const handleRelationshipAction = async () => {
    const targetUserPublicId = profile?.voPublicId?.trim();
    if (!targetUserPublicId || !loggedIn || isOwnProfile) return;

    await requests.confirm(async action => {
      const operationKey = getStableUserInteractionOperationKey(action, targetUserPublicId);
      const result = action === 'block'
        ? await blockUser(targetUserPublicId, operationKey, t)
        : await unblockUser(targetUserPublicId, operationKey, t);

      // 离开主页后仍需完成原操作并通知同账号页面，不能代新账号清理或广播。
      completeUserInteractionOperation(action, targetUserPublicId, { accountKey: currentUserId.trim(), operationKey });
      const viewer = useUserStore.getState();
      if (!useAuthStore.getState().isAuthenticated || viewer.userId !== currentUserId || viewer.tenantId !== tenantId) return;
      publishUserInteractionChanged({ voRelationshipVersion: result.voRelationshipVersion });
    });
  };

  const handleBackLinkClick = (event: MouseEvent<HTMLAnchorElement>) => {
    if (!shouldHandleProfileLinkInternally(event)) {
      return;
    }

    event.preventDefault();
    handleBack();
  };

  const handleForumTargetLinkClick = (
    event: MouseEvent<HTMLAnchorElement>,
    postId: string,
    commentId?: string
  ) => {
    if (!shouldHandleProfileLinkInternally(event)) {
      return;
    }

    event.preventDefault();
    onNavigateToForumPost(postId, commentId);
  };

  return (
    <div className={styles.page} ref={pageRef}>
      <PublicShellHeader
        brandMark="人"
        brandName={t('profile.public.title')}
        brandSubline={t('profile.public.shellLabel')}
        onBrandClick={() => pageRef.current?.scrollTo({ top: 0, behavior: 'smooth' })}
        loginLabel={t('public.shell.loginAction')}
      />

      <main className={styles.main}>
        {loadingProfile ? (
          <PublicStatusCard
            tone="loading"
            title={t('profile.publicLoading')}
            description={t('profile.public.intro')}
          />
        ) : profileError ? (
          <PublicStatusCard
            tone={profileNotFound ? 'notFound' : 'error'}
            title={profileNotFound ? t('profile.public.notFoundTitle') : t('profile.public.loadFailedTitle')}
            description={profileNotFound ? t('profile.public.notFoundDescription') : profileError}
            primaryAction={profileNotFound
              ? undefined
              : {
                  label: t('common.retry'),
                  onClick: () => setProfileReloadToken((current) => current + 1)
                }}
            secondaryAction={{
              label: backLabel,
              href: backHref,
              onClick: handleBack
            }}
          />
        ) : !profile ? (
          <PublicStatusCard
            tone="empty"
            title={t('profile.public.notFoundTitle')}
            description={t('profile.public.notFoundDescription')}
            secondaryAction={{
              label: backLabel,
              href: backHref,
              onClick: handleBack,
            }}
          />
        ) : (
          <div className={styles.profileLayout}>
            <div className={styles.profileMain}>
              <section className={styles.summaryCard}>
                <div className={styles.profileCover} aria-hidden="true">
                  <span className={styles.coverSeal}>R</span>
                  <span className={styles.coverPattern} />
                </div>
                <div className={styles.summarySurface}>
                  <div className={styles.summaryHeader}>
                    <span className={styles.readOnlyBadge}>{t('profile.public.readOnlyBadge')}</span>
                  </div>

                  <div className={styles.profileIdentityGrid}>
                    <div className={styles.profileIdentityPrimary}>
                      <div
                        className={styles.avatar}
                        style={avatarUrl ? undefined : buildAvatarStyle(displayName)}
                      >
                        {avatarUrl ? (
                          <img className={styles.avatarImage} src={avatarUrl} alt={displayName} loading="lazy" />
                        ) : (
                          <span aria-hidden="true">{buildAvatarText(displayName)}</span>
                        )}
                      </div>
                      <div className={styles.identityText}>
                        <div className={styles.userNameRow}>
                          <h1 className={styles.userName}>{displayName}</h1>
                          <UserAdornment adornment={profile?.voAdornment} density="regular" />
                        </div>
                        {displayHandle ? (
                          <p className={styles.displayName}>{displayHandle}</p>
                        ) : null}
                        <p className={styles.profileBio}>{t('profile.public.bioEmpty')}</p>
                      </div>
                    </div>

                    <div className={styles.levelPanel}>
                      <span className={styles.levelLabel}>{t('profile.public.levelLabel')}</span>
                      <div className={styles.levelValueRow}>
                        <strong>Lv.{profile?.voCurrentLevel}</strong>
                        <span className={styles.levelNameBadge}>
                          {profile?.voCurrentLevelName?.trim() || t('profile.public.levelNameUnavailable')}
                        </span>
                      </div>
                      <p className={styles.joinedAt}>
                        {t('profile.publicSince', {
                          time: formatDateTimeByTimeZone(profile?.voCreateTime ?? '', displayTimeZone)
                        })}
                      </p>
                    </div>

                    <div className={styles.profileAuthority}>
                      <div className={styles.statsGrid} aria-busy={loadingStats}>
                        {loadingStats ? (
                          <div className={styles.statsLoading} role="status">
                            <Icon icon="mdi:progress-clock" size={18} />
                            <span>{t('profile.public.statsLoading')}</span>
                          </div>
                        ) : null}
                        {stats ? (
                          <>
                            <div className={styles.statCard}>
                              <span className={styles.statValue}>{stats.voPostCount}</span>
                              <span className={styles.statLabel}>{t('profile.stats.postsLabel')}</span>
                            </div>
                            <div className={styles.statCard}>
                              <span className={styles.statValue}>{stats.voCommentCount}</span>
                              <span className={styles.statLabel}>{t('profile.stats.commentsLabel')}</span>
                            </div>
                            <div className={styles.statCard}>
                              <span className={styles.statValue}>{stats.voTotalLikeCount}</span>
                              <span className={styles.statLabel}>{t('profile.stats.likesLabel')}</span>
                            </div>
                          </>
                        ) : null}
                        {followStatus ? (
                          <div className={styles.statCard}>
                            <span className={styles.statValue}>{followStatus.voFollowerCount}</span>
                            <span className={styles.statLabel}>{t('profile.public.followersLabel')}</span>
                          </div>
                        ) : null}
                      </div>

                      <div className={styles.summaryActions}>
                        {!isOwnProfile ? (
                          <button
                            type="button"
                            className={styles.primaryButton}
                            onClick={() => void handleStartMessage()}
                            disabled={messageLoading || relationshipPending || (loggedIn && followStatus?.voCanDirectMessage !== true)}
                          >
                            <Icon icon={messageLoading ? 'mdi:progress-clock' : 'mdi:message-text-outline'} size={16} />
                            <span>{messageLoading
                              ? t('profile.public.messageStarting')
                              : loggedIn
                                ? t('profile.public.messageAction')
                                : t('profile.public.messageLoginAction')}</span>
                          </button>
                        ) : null}
                        {!isOwnProfile ? (
                          <button
                            type="button"
                            className={styles.secondaryButton}
                            onClick={() => void handleToggleFollow()}
                            disabled={followLoading || relationshipPending || (loggedIn && followStatus?.voCanFollow !== true)}
                            aria-pressed={loggedIn ? followStatus?.voIsFollowing === true : undefined}
                          >
                            <Icon icon={followStatus?.voIsFollowing ? 'mdi:account-check-outline' : 'mdi:account-plus-outline'} size={16} />
                            <span>{followLoading
                              ? t('profile.public.followLoading')
                              : !loggedIn
                                ? t('profile.public.followLoginAction')
                                : followStatus?.voIsFollowing
                                  ? t('profile.public.unfollowAction')
                                  : t('profile.public.followAction')}</span>
                          </button>
                        ) : null}
                        {!isOwnProfile && loggedIn && followStatus?.voIsBlockedByCurrentUser ? (
                          <button type="button" className={styles.secondaryButton} onClick={() => requests.select('unblock')}>
                            <Icon icon="mdi:shield-check-outline" size={16} />
                            <span>{t('userBlock.action.unblock')}</span>
                          </button>
                        ) : null}
                        {!isOwnProfile
                          && loggedIn
                          && followStatus
                          && !followStatus.voInteractionUnavailable
                          && profile?.voPublicId ? (
                            <button type="button" className={styles.secondaryButton} onClick={() => requests.select('block')}>
                              <Icon icon="mdi:account-cancel-outline" size={16} />
                              <span>{t('userBlock.action.block')}</span>
                            </button>
                          ) : null}
                        <button
                          type="button"
                          className={`${styles.secondaryButton} ${styles.shareButton}`}
                          onClick={() => void copyShareLink()}
                          disabled={shareBusy}
                        >
                          <Icon icon={shareBusy ? 'mdi:progress-clock' : 'mdi:link-variant'} size={16} />
                          <span>{shareBusy ? t('profile.public.shareSubmitting') : t('profile.public.shareAction')}</span>
                        </button>
                      </div>
                    </div>
                  </div>

                  {statsError && !loadingStats ? (
                    <div className={styles.statsFeedback} role="status">
                      <span>{t('profile.public.statsUnavailable')}</span>
                      <button type="button" className={styles.inlineLinkButton} onClick={() => setStatsReloadToken((current) => current + 1)}>
                        {t('common.retry')}
                      </button>
                    </div>
                  ) : null}
                  {shareState !== 'idle' ? (
                    <p className={styles.shareFeedback} data-state={shareState}>
                      {shareState === 'success' ? t('profile.public.shareSuccess') : t('profile.public.shareFailed')}
                    </p>
                  ) : null}
                  {followError && !relationshipAction ? (
                    <div className={styles.followFeedback} role="status">
                      {followError}
                      {!followStatus && (
                        <button type="button" className={styles.inlineLinkButton} onClick={() => void requests.refresh()}>
                          {t('common.retry')}
                        </button>
                      )}
                    </div>
                  ) : null}
                  {messageError ? (
                    <p className={styles.messageFeedback} role="alert">
                      {messageError} {t('profile.public.messageRetryHint')}
                    </p>
                  ) : null}
                  {!isOwnProfile && loggedIn && followStatus?.voInteractionUnavailable ? (
                    <p className={styles.relationshipFeedback} role="status">{t('userBlock.interactionUnavailable')}</p>
                  ) : null}
                </div>
              </section>

              {profile?.voPet ? <PublicPetCard pet={profile.voPet} /> : null}
              {profile && <CommunityBadgesSection key={`${profile.voUserId}:${isOwnProfile}`}
                ownProfile={isOwnProfile} publicBadges={profile.voCommunityBadges ?? []} timeZone={displayTimeZone} />}

              <section className={styles.contentCard}>
                <div className={styles.contentHeader}>
                  <div className={styles.contentHeaderText}>
                    <p className={styles.kicker}>{t('profile.public.contentKicker')}</p>
                    <h2 className={styles.sectionTitle}>{t('profile.public.contentTitle')}</h2>
                    <p className={styles.contentDescription}>{t('profile.public.contentDescription')}</p>
                  </div>
                  <div className={styles.tabs}>
                    <a
                      className={`${styles.tabButton} ${route.tab === 'posts' ? styles.tabButtonActive : ''}`}
                      href={buildPublicProfilePath({ kind: 'detail', userId: profileRouteIdentifier, tab: 'posts', page: 1 })}
                      aria-current={route.tab === 'posts' ? 'page' : undefined}
                      onClick={(event) => {
                        if (!shouldHandleProfileLinkInternally(event)) {
                          return;
                        }

                        event.preventDefault();
                        handleTabChange('posts');
                      }}
                    >
                      {t('profile.tab.userPosts')}
                    </a>
                    <a
                      className={`${styles.tabButton} ${route.tab === 'comments' ? styles.tabButtonActive : ''}`}
                      href={buildPublicProfilePath({ kind: 'detail', userId: profileRouteIdentifier, tab: 'comments', page: 1 })}
                      aria-current={route.tab === 'comments' ? 'page' : undefined}
                      onClick={(event) => {
                        if (!shouldHandleProfileLinkInternally(event)) {
                          return;
                        }

                        event.preventDefault();
                        handleTabChange('comments');
                      }}
                    >
                      {t('profile.tab.userComments')}
                    </a>
                  </div>
                </div>

              {loadingContent ? (
                <PublicStatusCard
                  tone="loading"
                  title={t('common.loading')}
                  description={route.tab === 'posts' ? t('profile.public.postsDescription') : t('profile.public.commentsDescription')}
                />
              ) : contentError ? (
                <PublicStatusCard
                  tone="error"
                  title={t('profile.public.contentLoadFailedTitle')}
                  description={contentError}
                  primaryAction={{
                    label: t('common.retry'),
                    onClick: () => setContentReloadToken((current) => current + 1)
                  }}
                />
              ) : route.tab === 'posts' ? (
                posts.length === 0 ? (
                  <PublicStatusCard
                    tone="empty"
                    title={t('profile.public.postsEmptyTitle')}
                    description={t('profile.public.postsEmptyDescription')}
                  />
                ) : (
                  <div className={styles.list}>
                    {posts.map((post) => {
                      const target = resolvePublicProfilePostForumTarget(post);
                      const href = buildProfileForumTargetHref(target.postId);

                      return (
                        <a
                          key={String(post.voId)}
                          className={styles.contentItem}
                          href={href}
                          onClick={(event) => handleForumTargetLinkClick(event, target.postId)}
                        >
                          <div className={styles.itemTopRow}>
                            <span className={styles.itemType}>{t('profile.tab.userPosts')}</span>
                            <span className={styles.itemTime}>
                              {formatDateTimeByTimeZone(post.voCreateTime, displayTimeZone)}
                            </span>
                          </div>
                          <h3 className={styles.itemTitle}>{post.voTitle}</h3>
                          <p className={styles.itemExcerpt}>{buildExcerpt(post) || t('profile.public.noSummary')}</p>
                          <div className={styles.itemFooter}>
                            <div className={styles.itemMeta}>
                              <span>{t('profile.stats.likes', { count: post.voLikeCount ?? 0 })}</span>
                              <span>{t('profile.stats.comments', { count: post.voCommentCount ?? 0 })}</span>
                              <span>{t('forum.postDetail.views', { count: post.voViewCount ?? 0 })}</span>
                            </div>
                            <span className={styles.itemAction}>
                              <Icon icon="mdi:arrow-right" size={16} />
                              <span>{t('profile.public.openPostDetail')}</span>
                            </span>
                          </div>
                        </a>
                      );
                    })}
                  </div>
                )
              ) : comments.length === 0 ? (
                <PublicStatusCard
                  tone="empty"
                  title={t('profile.public.commentsEmptyTitle')}
                  description={t('profile.public.commentsEmptyDescription')}
                />
              ) : (
                <div className={styles.list}>
                  {comments.map((comment) => {
                    const target = resolvePublicProfileCommentForumTarget(comment);
                    const href = buildProfileForumTargetHref(target.postId, target.commentId);

                    return (
                      <a
                        key={String(comment.voId)}
                        className={styles.contentItem}
                        href={href}
                        onClick={(event) => handleForumTargetLinkClick(event, target.postId, target.commentId)}
                      >
                        <div className={styles.itemTopRow}>
                          <span className={styles.itemType}>{t('profile.tab.userComments')}</span>
                          <span className={styles.itemTime}>
                            {formatDateTimeByTimeZone(comment.voCreateTime, displayTimeZone)}
                          </span>
                        </div>
                        {comment.voReplyToUserName && (
                          <p className={styles.replyMeta}>
                            @{comment.voReplyToUserName}
                            {comment.voReplyToCommentSnapshot ? ` · ${comment.voReplyToCommentSnapshot}` : ''}
                          </p>
                        )}
                        <p className={styles.commentContent}>{comment.voContent}</p>
                        <div className={styles.itemFooter}>
                          <div className={styles.itemMeta}>
                            <span>{t('profile.stats.likes', { count: comment.voLikeCount ?? 0 })}</span>
                          </div>
                          <span className={styles.itemAction}>
                            <Icon icon="mdi:comment-arrow-right-outline" size={16} />
                            <span>{t('profile.public.openCommentContext')}</span>
                          </span>
                        </div>
                      </a>
                    );
                  })}
                </div>
              )}

              {totalPages > 1 && !loadingContent && !contentError && (
                <div className={styles.pagination}>
                  {route.page === 1 ? (
                    <button type="button" className={styles.paginationButton} disabled>
                      {t('common.previousPage')}
                    </button>
                  ) : (
                    <a
                      className={styles.paginationButton}
                      href={buildPublicProfilePath({
                        kind: 'detail',
                        userId: profileRouteIdentifier,
                        tab: route.tab,
                        page: route.page - 1
                      })}
                      onClick={(event) => handleProfileRouteLinkClick(event, {
                        kind: 'detail',
                        userId: profileRouteIdentifier,
                        tab: route.tab,
                        page: route.page - 1
                      })}
                    >
                      {t('common.previousPage')}
                    </a>
                  )}
                  <span className={styles.pageInfo}>
                    {t('common.pageInfo', { current: route.page, total: totalPages })}
                  </span>
                  {route.page === totalPages ? (
                    <button type="button" className={styles.paginationButton} disabled>
                      {t('common.nextPage')}
                    </button>
                  ) : (
                    <a
                      className={styles.paginationButton}
                      href={buildPublicProfilePath({
                        kind: 'detail',
                        userId: profileRouteIdentifier,
                        tab: route.tab,
                        page: route.page + 1
                      })}
                      onClick={(event) => handleProfileRouteLinkClick(event, {
                        kind: 'detail',
                        userId: profileRouteIdentifier,
                        tab: route.tab,
                        page: route.page + 1
                      })}
                    >
                      {t('common.nextPage')}
                    </a>
                  )}
                </div>
              )}
              </section>
            </div>

            <aside className={styles.profileRail} aria-label={t('profile.public.railLabel')}>
              <section className={styles.railPanel}>
                <h2 className={styles.railTitle}>{t('profile.public.sourceRailTitle')}</h2>
                <a className={`${styles.railRow} ${styles.summaryBackLink}`} href={backHref} onClick={handleBackLinkClick}>
                  <Icon icon="mdi:arrow-left" size={16} />
                  <span className={styles.railRowBody}>
                    <span className={styles.railRowTitle}>{backLabel}</span>
                    <span className={styles.railRowMeta}>{t('profile.public.sourceRailBackMeta')}</span>
                  </span>
                </a>
                <a className={styles.railRow} href={leaderboardHref}>
                  <Icon icon="mdi:trophy-outline" size={16} />
                  <span className={styles.railRowBody}>
                    <span className={styles.railRowTitle}>{t('profile.public.sourceRailLeaderboardTitle')}</span>
                    <span className={styles.railRowMeta}>{t('profile.public.sourceRailLeaderboardMeta')}</span>
                  </span>
                </a>
                <button type="button" className={styles.railRowButton} onClick={() => void copyShareLink()} disabled={shareBusy}>
                  <Icon icon={shareBusy ? 'mdi:progress-clock' : 'mdi:link-variant'} size={16} />
                  <span className={styles.railRowBody}>
                    <span className={styles.railRowTitle}>{t('profile.public.sourceRailShareTitle')}</span>
                    <span className={styles.railRowMeta}>{t('profile.public.sourceRailShareMeta')}</span>
                  </span>
                </button>
              </section>

              <section className={styles.railPanel}>
                <h2 className={styles.railTitle}>{t('profile.public.readingGuide.boundaryTitle')}</h2>
                <p className={styles.railText}>{t('profile.public.readingGuide.boundaryDescription')}</p>
                <div className={styles.railFocusList}>
                  {profileGuideFocusItems.map((item) => (
                    <article key={item.labelKey} className={styles.railFocusItem}>
                      <span className={styles.railFocusLabel}>{t(item.labelKey)}</span>
                      <span className={styles.railFocusValue}>{t(item.valueKey)}</span>
                    </article>
                  ))}
                </div>
                <ul className={styles.railBoundaryList}>
                  {profileGuideBoundaryItems.map((itemKey) => (
                    <li key={itemKey}>{t(itemKey)}</li>
                  ))}
                </ul>
              </section>
            </aside>
          </div>
        )}
      </main>

      {relationshipAction && (
        <div className={styles.relationshipConfirmBackdrop} role="presentation">
          <section
            className={styles.relationshipConfirmDialog}
            role="dialog"
            aria-modal="true"
            aria-labelledby="profile-relationship-confirm-title"
          >
            <p className={styles.relationshipConfirmKicker}>{t('userBlock.confirm.kicker')}</p>
            <h2 id="profile-relationship-confirm-title">
              {t(relationshipAction === 'block'
                ? 'userBlock.confirm.blockTitle'
                : 'userBlock.confirm.unblockTitle', { name: displayName })}
            </h2>
            <p>
              {t(relationshipAction === 'block'
                ? 'userBlock.confirm.blockDescription'
                : 'userBlock.confirm.unblockDescription')}
            </p>
            <ul>
              <li>{t('userBlock.confirm.followImpact')}</li>
              <li>{t('userBlock.confirm.directImpact')}</li>
              <li>{t('userBlock.confirm.publicImpact')}</li>
            </ul>
            {followError && <p role="alert">{followError}</p>}
            <div className={styles.relationshipConfirmActions}>
              <button type="button" autoFocus disabled={relationshipPending} onClick={() => requests.select(null)}>
                {t('common.cancel')}
              </button>
              <button
                type="button"
                data-primary="true"
                disabled={relationshipPending}
                onClick={() => void handleRelationshipAction()}
              >
                {relationshipPending
                  ? t('common.loading')
                  : t(relationshipAction === 'block' ? 'userBlock.action.block' : 'userBlock.action.unblock')}
              </button>
            </div>
          </section>
        </div>
      )}
    </div>
  );
};
