import { useEffect, useState } from 'react';
import { useTranslation } from 'react-i18next';
import { Icon } from '@radish/ui/icon';
import { WebStateSlot } from '@/components/web-shell';
import { getApiBaseUrl } from '@/config/env';
import { PublicShellHeader } from '@/public/components/PublicShellHeader';
import { redirectToLogin } from '@/services/auth';
import { bootstrapAuth, hydrateAuthUser } from '@/services/authBootstrap';
import { useAuthStore } from '@/stores/authStore';
import { useUserStore } from '@/stores/userStore';
import { log } from '@/utils/logger';
import { FarmBoard } from './FarmBoard';
import { FARM_ENTRY_PATH } from './farmRouteState';
import styles from './Farm.module.css';

export const FarmEntry = () => {
  const { t } = useTranslation();
  const authenticated = useAuthStore(state => state.isAuthenticated);
  const recovering = useAuthStore(state => state.isSessionRecovering);
  const userId = useUserStore(state => state.userId);
  const [authReady, setAuthReady] = useState(false);

  useEffect(() => {
    const apiBaseUrl = getApiBaseUrl();
    const cleanup = bootstrapAuth({ apiBaseUrl });
    let active = true;
    void hydrateAuthUser({ apiBaseUrl })
      .catch((error: unknown) => log.warn('FarmEntry', '农场登录态初始化失败', error))
      .finally(() => { if (active) setAuthReady(true); });
    return () => {
      active = false;
      cleanup();
    };
  }, []);

  useEffect(() => {
    document.title = `${t('farm.title')} · Radish`;
  }, [t]);

  const checking = !authReady || recovering;
  const signedIn = authenticated && userId.trim().length > 0;

  return (
    <div className={styles.page}>
      <PublicShellHeader
        variant="private"
        activeKey="workbench"
        brandMark="萝"
        brandName="Radish"
        brandSubline=""
        onBrandClick={() => { window.location.href = '/workbench'; }}
      />
      <main className={styles.main}>
        <header className={styles.heading}>
          <a href="/workbench" className={styles.back}><Icon icon="mdi:arrow-left" size={18} />{t('farm.back')}</a>
          <h1>{t('farm.title')}</h1>
        </header>
        {checking || !signedIn ? (
          <WebStateSlot
            tone={checking ? 'loading' : 'auth'}
            title={t(checking ? 'farm.loading' : 'farm.login')}
            description={t(checking ? 'farm.loadingHint' : 'farm.loginHint')}
            actions={checking ? [] : [{
              label: t('farm.loginAction'),
              onClick: () => redirectToLogin({ returnPath: FARM_ENTRY_PATH }),
            }]}
          />
        ) : <FarmBoard key={userId} />}
      </main>
    </div>
  );
};
