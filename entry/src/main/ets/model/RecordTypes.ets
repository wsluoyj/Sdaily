/**
 * 数据类型定义（字段语义与 Android 端共享，保证跨端备份恢复）
 */

export class RecordItem {
  id: number = 0
  date: string = ''          // yyyy-MM-dd
  time: string = ''          // HH:mm
  method: number = 0         // 0性生活 1自慰 2春梦 3其他
  toys: boolean = false      // 自慰·使用器具
  durationMin: number = -1   // 时长(分)，-1=未填
  rating: number = 0         // 满意度 1-5，0=未评
  partnerId: number = -1     // 伴侣，-1=无
  partnerName: string = ''   // 伴侣名快照
  location: string = ''
  internal: number = -1      // 是否内射：-1未设 0否 1是
  protectedAct: boolean = false // 防护
  note: string = ''
  created: string = ''
  updated: string = ''

  methodLabel(): string {
    let label = (this.method >= 0 && this.method <= 3) ? ['性生活', '自慰', '春梦', '其他'][this.method] : '其他'
    if (this.method === 1 && this.toys) label = '自慰 · 器具'
    return label
  }
}

export class Partner {
  id: number = 0
  name: string = ''
  archived: boolean = false
  created: string = ''
}

/** 设置键 */
export class PrefKeys {
  static readonly lockEnabled: string = 'lock_enabled'
  static readonly reminderTime: string = 'reminder_time'   // HH:mm
  static readonly reminderEnabled: string = 'reminder_enabled'
  static readonly lastBackup: string = 'last_backup'
}
