import { lazy, startTransition, useCallback, useEffect, useLayoutEffect, useRef, useState, type ElementType } from 'react';
import { BootstrapGate } from '@/bootstrap/BootstrapGate';
import { BrowserNavigationLockContext, type BrowserNavigationLockUpdater } from '@/bootstrap/browserNavigationLock';
import {
  resolveBrowserEntryKind,
  resolveBrowserEntryProfile,
  type BrowserEntryKind,
} from '@/bootstrap/entryRoute';

const OidcCallbackPage = lazy(() => import('@/auth/OidcCallbackPage').then((module) => ({ default: module.OidcCallbackPage })));
const CircleEntry = lazy(() => import('@/circle/CircleEntry').then((module) => ({ default: module.CircleEntry })));
const MeEntry = lazy(() => import('@/me/MeEntry').then((module) => ({ default: module.MeEntry })));
const MessagesEntry = lazy(() => import('@/messages/MessagesEntry').then((module) => ({ default: module.MessagesEntry })));
const NotificationsEntry = lazy(() => import('@/notifications/NotificationsEntry').then((module) => ({ default: module.NotificationsEntry })));
const PetEntry = lazy(() => import('@/pet/PetEntry').then((module) => ({ default: module.PetEntry })));
const FarmEntry = lazy(() => import('@/farm/FarmEntry').then((module) => ({ default: module.FarmEntry })));
const ShopEntry = lazy(() => import('@/shop/ShopEntry').then((module) => ({ default: module.ShopEntry })));
const DocsAuthorEntry = lazy(() => import('@/docs/DocsAuthorEntry').then((module) => ({ default: module.DocsAuthorEntry })));
const WorkbenchEntry = lazy(() => import('@/workbench/WorkbenchEntry').then((module) => ({ default: module.WorkbenchEntry })));
const RootEntry = lazy(() => import('@/desktop/RootEntry').then((module) => ({ default: module.RootEntry })));
const PublicEntry = lazy(() => import('@/public/PublicEntry').then((module) => ({ default: module.PublicEntry })));
const NotFoundEntry = lazy(() => import('@/boundary/NotFoundEntry').then((module) => ({ default: module.NotFoundEntry })));

function getCurrentEntryKind(): BrowserEntryKind {
  return resolveBrowserEntryKind(window.location.pathname);
}

function resolveEntryComponent(entryKind: BrowserEntryKind): ElementType {
  switch (entryKind) {
    case 'oidc':
      return OidcCallbackPage;
    case 'messages':
      return MessagesEntry;
    case 'notifications':
      return NotificationsEntry;
    case 'pet':
      return PetEntry;
    case 'farm':
      return FarmEntry;
    case 'me':
      return MeEntry;
    case 'circle':
      return CircleEntry;
    case 'shop':
      return ShopEntry;
    case 'docs-author':
      return DocsAuthorEntry;
    case 'workbench':
      return WorkbenchEntry;
    case 'public':
      return PublicEntry;
    case 'desktop':
      return RootEntry;
    case 'not-found':
      return NotFoundEntry;
  }
}

export function BrowserAppRouter() {
  const [entryKind, setEntryKind] = useState<BrowserEntryKind>(() => getCurrentEntryKind());
  const navigationLocksRef = useRef<Set<symbol>>(new Set());
  const updateNavigationLock = useCallback<BrowserNavigationLockUpdater>((token, locked) => {
    const current = navigationLocksRef.current;
    if (current.has(token) === locked) {
      return;
    }

    const next = new Set(current);
    if (locked) {
      next.add(token);
    } else {
      next.delete(token);
    }
    navigationLocksRef.current = next;
  }, []);

  useEffect(() => {
    const handlePopState = () => {
      const navigationLocked = navigationLocksRef.current.size > 0;
      if (navigationLocked) {
        return;
      }

      startTransition(() => {
        setEntryKind(getCurrentEntryKind());
      });
    };

    window.addEventListener('popstate', handlePopState);
    return () => {
      window.removeEventListener('popstate', handlePopState);
    };
  }, []);

  useLayoutEffect(() => {
    document.documentElement.dataset.rdProfile = resolveBrowserEntryProfile(entryKind);
  }, [entryKind]);

  const Page = resolveEntryComponent(entryKind);
  return (
    <BootstrapGate>
      <BrowserNavigationLockContext.Provider value={updateNavigationLock}>
        <Page />
      </BrowserNavigationLockContext.Provider>
    </BootstrapGate>
  );
}
