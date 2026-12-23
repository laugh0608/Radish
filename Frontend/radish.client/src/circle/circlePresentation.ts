import { getIntlLocale } from '../locales/language.ts';
import { formatDateTimeByTimeZone } from '../utils/dateTime.ts';

export function circleUserEmptyKeys(tab: 'following' | 'followers', total: number) {
  // 关系先分页，再过滤不可显示的用户。只有列表总数为零才能判断整个列表为空。
  if (total > 0) {
    return { title: 'circle.empty.noVisibleUsersTitle', description: 'circle.empty.noVisibleUsersDescription' } as const;
  }

  return tab === 'following'
    ? { title: 'circle.empty.followingTitle', description: 'circle.followingEmpty' } as const
    : { title: 'circle.empty.followersTitle', description: 'circle.followersEmpty' } as const;
}

export function formatCircleNumber(value: number, language?: string): string {
  return new Intl.NumberFormat(getIntlLocale(language)).format(value);
}

export function formatCircleDateTime(
  value: string | Date | number | null | undefined,
  timeZoneId: string,
  language?: string,
  fallback: string = '-',
): string {
  return formatDateTimeByTimeZone(value, timeZoneId, fallback, getIntlLocale(language));
}
