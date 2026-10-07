/**
 * 全局主题：低饱和护眼色（与 Android 端 Material 色板对齐）
 */
export class Theme {
  static readonly bg: string = '#EEF3E8'            // 页面背景
  static readonly card: string = '#F6F9F2'          // 卡片/底栏 surface
  static readonly cardAlt: string = '#E8F0E0'       // 豆沙绿
  static readonly input: string = '#F2F5EC'         // 输入框
  static readonly primary: string = '#6FA287'       // 主题绿
  static readonly primaryDark: string = '#4E8168'   // 深绿
  static readonly primaryContainer: string = '#DCEBDF'
  static readonly onPrimaryContainer: string = '#1F3A2A'
  static readonly line: string = '#B7C6B8'          // outline
  static readonly lineSoft: string = '#DEE8DC'      // surfaceVariant
  static readonly text: string = '#2D3A31'
  static readonly textSub: string = '#556459'       // onSurfaceVariant
  static readonly danger: string = '#B3645C'
  static readonly star: string = '#D9A441'
  static readonly white: string = '#FFFFFF'
  static readonly heat: string[] = ['#E3ECE0', '#BCD4C2', '#8FBBA0', '#6FA287', '#4E7D63']

  // 卡片阴影
  static readonly cardShadow: ShadowOptions = {
    radius: 14,
    color: '#143A4A3C',
    offsetX: 0,
    offsetY: 4
  }
  static readonly softShadow: ShadowOptions = {
    radius: 8,
    color: '#0F3A4A3C',
    offsetX: 0,
    offsetY: 2
  }
  static readonly fabShadow: ShadowOptions = {
    radius: 12,
    color: '#334E8168',
    offsetX: 0,
    offsetY: 5
  }

  static methodColor(m: number): string {
    if (m === 0) return '#6FA287'
    if (m === 1) return '#8A93C2'
    if (m === 2) return '#C293B4'
    return '#A8A39B'
  }
}

/** 方式枚举（与 Android 端一致：0 性生活 / 1 自慰 / 2 春梦 / 3 其他） */
export const METHOD_NAMES: string[] = ['性生活', '自慰', '春梦', '其他']
