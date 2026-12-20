/**
 * 数据类型定义（字段语义与 Android 端共享，保证跨端备份恢复）
 */

export class RecordItem {
  id: number = 0
  date: string = ''          // yyyy-MM-dd
  time: string = ''          // HH:mm
  method: number = 0         // 0性生活 1自慰 2春梦 3其他
  toys: boolean = false      // 自慰·使用器具
  acts: string = ''          // 性生活行为，逗号分隔：oral,chest,foot,anal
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
    if (this.method === 0) {
      const names = actNames(this.acts)
      if (names.length > 0) label = `${label} · ${names.join('、')}`
    }
    return label
  }
}

/** 性生活行为可选项（存储键 / 显示名）；最后一项为自定义「其他」 */
export const ACT_KEYS: string[] = ['oral', 'chest', 'foot', 'anal', 'other']
export const ACT_NAMES: string[] = ['口交', '胸交', '足交', '后庭', '其他']
const OTHER_PREFIX: string = 'other:'

/** "oral,anal" -> ["口交", "后庭"]；"other:按摩" -> ["按摩"] */
export function actNames(acts: string): string[] {
  const out: string[] = []
  if (acts === '') {
    return out
  }
  for (const k of acts.split(',')) {
    if (k.startsWith(OTHER_PREFIX)) {
      const t = k.substring(OTHER_PREFIX.length).trim()
      if (t !== '') {
        out.push(t)
      }
    } else if (k === 'other') {
      out.push('其他')
    } else {
      const i = ACT_KEYS.indexOf(k)
      if (i >= 0 && i < ACT_NAMES.length - 1) {
        out.push(ACT_NAMES[i])
      }
    }
  }
  return out
}

/** 取「其他」的自定义文本（无则为空） */
export function actOtherText(acts: string): string {
  if (acts === '') {
    return ''
  }
  for (const k of acts.split(',')) {
    if (k.startsWith(OTHER_PREFIX)) {
      return k.substring(OTHER_PREFIX.length)
    }
  }
  return ''
}

/** 是否勾选了「其他」 */
export function hasOtherAct(acts: string): boolean {
  if (acts === '') {
    return false
  }
  for (const k of acts.split(',')) {
    if (k === 'other' || k.startsWith(OTHER_PREFIX)) {
      return true
    }
  }
  return false
}

/** ["口交","后庭"] 或 "口交、后庭" -> "oral,anal"；无法识别的项归入 other:文本 */
export function actsFromNames(text: string): string {
  const keys: string[] = []
  const parts = text.split(/[、,，\/]/)
  for (const p of parts) {
    const name = p.trim()
    if (name === '') {
      continue
    }
    const i = ACT_NAMES.indexOf(name)
    if (i >= 0) {
      // 「其他」对应键 other，其余为固定键
      if (keys.indexOf(ACT_KEYS[i]) < 0) {
        keys.push(ACT_KEYS[i])
      }
    } else {
      const other = `${OTHER_PREFIX}${name}`
      if (keys.indexOf(other) < 0) {
        keys.push(other)
      }
    }
  }
  return keys.join(',')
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
  static readonly lastBackup: string = 'last_backup'
  /** 上次新建记录时选择的表单值（用于下次新建时预填） */
  static readonly lastForm: string = 'last_form'
}
