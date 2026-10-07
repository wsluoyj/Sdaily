/**
 * 全局主题：低饱和护眼色（与 Android 端一致）
 */
export class Theme {
  static readonly bg: string = '#EEF3E8'          // 页面背景 浅绿灰
  static readonly card: string = '#F7FAF2'        // 卡片背景
  static readonly cardAlt: string = '#E8F0E0'     // 卡片/日志区 豆沙绿
  static readonly input: string = '#F2F5EC'       // 输入框 更浅绿
  static readonly primary: string = '#6FA287'     // 主题绿
  static readonly primaryDark: string = '#5B8A70' // 按下/深绿
  static readonly line: string = '#D8E2D0'        // 描边/分隔线
  static readonly text: string = '#2F3B33'        // 主文字
  static readonly textSub: string = '#6B7A6F'     // 次要文字
  static readonly danger: string = '#B3645C'      // 危险/删除
  static readonly star: string = '#D9A441'        // 星级
  static readonly heat: string[] = ['#E3ECE0', '#BCD4C2', '#8FBBA0', '#6FA287', '#4E7D63']

  // 记录方式色
  static methodColor(m: number): string {
    if (m === 0) return '#6FA287'
    if (m === 1) return '#8A93C2'
    if (m === 2) return '#C293B4'
    return '#A8A39B'
  }
}

/** 方式枚举（与 Android 端一致：0 性生活 / 1 自慰 / 2 春梦 / 3 其他） */
export const METHOD_NAMES: string[] = ['性生活', '自慰', '春梦', '其他']
