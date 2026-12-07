import { useEffect, useRef, useState } from 'react';
import { useTranslation } from 'react-i18next';
import { ApiResponseError, applyFarmAction, getMyFarm, type FarmActionKind, type FarmOperation, type FarmVo } from '@radish/http';
import { Button } from '@radish/ui/button';
import { Icon } from '@radish/ui/icon';
import { WebStateSlot } from '@/components/web-shell';
import styles from './Farm.module.css';

type FarmView = { farm: FarmVo; receivedAt: number };
type PendingAction = { kind: FarmActionKind; operation: FarmOperation };

const plotIcons = { Empty: 'mdi:shovel', Growing: 'mdi:sprout', Ready: 'mdi:carrot' };
const actionIcons = { ClaimSeed: 'mdi:seed-outline', Plant: 'mdi:sprout', Harvest: 'mdi:basket-outline' };

export const FarmBoard = () => {
  const { t, i18n } = useTranslation();
  const [view, setView] = useState<FarmView | null>(null);
  const [loadError, setLoadError] = useState(false);
  const [loadAttempt, setLoadAttempt] = useState(0);
  const [tick, setTick] = useState(0);
  const [pending, setPending] = useState<PendingAction | null>(null);
  const [submitting, setSubmitting] = useState(false);
  const [errorKey, setErrorKey] = useState<string | null>(null);
  const [receipt, setReceipt] = useState<FarmActionKind | null>(null);
  const writeInFlight = useRef(false);

  useEffect(() => {
    const controller = new AbortController();
    void getMyFarm(controller.signal).then((farm) => {
      if (!controller.signal.aborted) setView({ farm, receivedAt: performance.now() });
    }).catch(() => {
      if (!controller.signal.aborted) setLoadError(true);
    });
    return () => controller.abort();
  }, [loadAttempt]);

  const farm = view?.farm;
  const remainingSeconds = farm?.voReadyAtUtc && view ? Math.max(0, Math.ceil((
    Date.parse(farm.voReadyAtUtc) - Date.parse(farm.voServerNowUtc) - Math.max(0, tick - view.receivedAt)
  ) / 1000)) : 0;
  const growing = farm?.voPlotState === 'Growing' && remainingSeconds > 0;
  useEffect(() => {
    if (!growing) return;
    const timer = window.setInterval(() => setTick(performance.now()), 500);
    return () => window.clearInterval(timer);
  }, [growing]);

  const reload = () => {
    setView(null);
    setLoadError(false);
    setLoadAttempt(attempt => attempt + 1);
  };

  if (!farm) {
    return (
      <WebStateSlot
        tone={loadError ? 'error' : 'loading'}
        title={t(loadError ? 'farm.loadError' : 'farm.loading')}
        description={t(loadError ? 'farm.loadErrorHint' : 'farm.loadingHint')}
        actions={loadError ? [{ label: t('farm.retry'), onClick: reload }] : []}
      />
    );
  }

  const plotState = farm.voPlotState === 'Growing' && !growing ? 'Ready' : farm.voPlotState;
  const action = plotState === 'Ready' ? 'Harvest' : farm.voSeedCount === '0' ? 'ClaimSeed' : 'Plant';
  const currentAction = pending?.kind ?? action;
  const countdown = `${Math.floor(remainingSeconds / 60)}:${String(remainingSeconds % 60).padStart(2, '0')}`;
  const number = new Intl.NumberFormat(i18n.resolvedLanguage);

  const run = async () => {
    if (writeInFlight.current) return;
    writeInFlight.current = true;
    setSubmitting(true);
    setErrorKey(null);
    setReceipt(null);
    try {
      const request = pending ?? {
        kind: action,
        operation: { operationId: globalThis.crypto.randomUUID(), expectedRevision: farm.voRevision },
      };
      setPending(request);
      const result = await applyFarmAction(request.kind, request.operation);
      setPending(null);
      setReceipt(result.voAction.voKind);
      setView({ farm: result.voFarm, receivedAt: performance.now() });
    } catch (error) {
      const status = error instanceof ApiResponseError ? error.httpStatus ?? error.statusCode : undefined;
      if (status === 409) {
        setPending(null);
        setErrorKey(error instanceof ApiResponseError && error.code === 'Farm.HarvestUnavailable'
          ? 'farm.waitForHarvest' : 'farm.stateChanged');
        reload();
      } else if (status && status >= 400 && status < 500 && status !== 408 && status !== 429) {
        setPending(null);
        setErrorKey('farm.actionError');
      } else {
        setErrorKey('farm.retryActionHint');
      }
    } finally {
      writeInFlight.current = false;
      setSubmitting(false);
    }
  };

  return (
    <div className={styles.board}>
      <section className={styles.plot} aria-labelledby="farm-plot-title">
        <div className={styles.plotArt} data-plot-state={plotState}>
          <Icon icon={plotIcons[plotState]} size={56} aria-hidden="true" />
        </div>
        <div className={styles.plotBody}>
          <h2 id="farm-plot-title" aria-live="polite">{t(`farm.plot.${plotState}`)}</h2>
          {growing ? (
            <>
              <p>{t('farm.remaining', { countdown })}</p>
              <progress className={styles.progress} aria-label={t('farm.progress')}
                max={farm.voGrowSeconds} value={Math.max(0, farm.voGrowSeconds - remainingSeconds)} />
            </>
          ) : <p>{t(`farm.hint.${action}`, { minutes: farm.voGrowSeconds / 60 })}</p>}
          {(!growing || pending) && (
            <Button className={styles.action} size="large" disabled={submitting}
              icon={<Icon icon={actionIcons[currentAction]} size={20} />} onClick={() => void run()}>
              {t(submitting ? 'farm.saving' : pending ? 'farm.retryAction' : `farm.action.${action}`)}
            </Button>
          )}
          {errorKey && <p className={styles.error} role="alert">{t(errorKey)}</p>}
          {receipt && <p className={styles.receipt} role="status">{t(`farm.receipt.${receipt}`)}</p>}
        </div>
      </section>
      <section className={styles.inventory} aria-labelledby="farm-inventory-title">
        <h2 id="farm-inventory-title">{t('farm.inventory')}</h2>
        <dl>
          <div><dt><Icon icon="mdi:seed-outline" size={22} />{t('farm.seed')}</dt><dd>{number.format(BigInt(farm.voSeedCount))}</dd></div>
          <div><dt><Icon icon="mdi:carrot" size={22} />{t('farm.crop')}</dt><dd>{number.format(BigInt(farm.voCropCount))}</dd></div>
        </dl>
      </section>
    </div>
  );
};
