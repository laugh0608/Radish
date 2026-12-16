export const FARM_ENTRY_PATH = '/farm';

export function isFarmPathname(pathname: string): boolean {
  return pathname === FARM_ENTRY_PATH || pathname === `${FARM_ENTRY_PATH}/`;
}
