import { relationalStore } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { RecordItem, Partner, PrefKeys } from './RecordTypes'

/**
 * 数据层：relationalStore（沙箱内加密存储，鸿蒙端等价 SQLCipher 依赖沙箱隔离）
 */
export class Db {
  private static store: relationalStore.RdbStore | null = null
  private static ready: Promise<void> | null = null
  /** UIAbility 上下文：保存给需要 UIAbility 级 context 的组件（如 userAuth）复用 */
  static uiCtx: common.UIAbilityContext | null = null

  static init(ctx: common.Context): Promise<void> {
    if (Db.ready !== null) {
      return Db.ready
    }
    Db.uiCtx = ctx as common.UIAbilityContext
    Db.ready = Db.doInit(ctx)
    return Db.ready
  }

  static async whenReady(): Promise<void> {
    if (Db.ready !== null) {
      await Db.ready
    }
  }

  private static async doInit(ctx: common.Context): Promise<void> {
    const cfg: relationalStore.StoreConfig = {
      name: 'sdaily.db',
      securityLevel: relationalStore.SecurityLevel.S3
    }
    Db.store = await relationalStore.getRdbStore(ctx, cfg)
    await Db.store.executeSql(
      `CREATE TABLE IF NOT EXISTS partners (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        archived INTEGER NOT NULL DEFAULT 0,
        created TEXT NOT NULL
      )`)
    await Db.store.executeSql(
      `CREATE TABLE IF NOT EXISTS records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        time TEXT NOT NULL,
        method INTEGER NOT NULL,
        toys INTEGER NOT NULL DEFAULT 0,
        acts TEXT NOT NULL DEFAULT '',
        durationMin INTEGER NOT NULL DEFAULT -1,
        rating INTEGER NOT NULL DEFAULT 0,
        partnerId INTEGER NOT NULL DEFAULT -1,
        partnerName TEXT NOT NULL DEFAULT '',
        location TEXT NOT NULL DEFAULT '',
        internal INTEGER NOT NULL DEFAULT -1,
        protectedAct INTEGER NOT NULL DEFAULT 0,
        note TEXT NOT NULL DEFAULT '',
        created TEXT NOT NULL,
        updated TEXT NOT NULL
      )`)
    await Db.store.executeSql(
      `CREATE TABLE IF NOT EXISTS settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL DEFAULT ''
      )`)
    // 旧版本升级：补充 records.acts 列（重复添加会抛错，忽略即可）
    try {
      await Db.store.executeSql(`ALTER TABLE records ADD COLUMN acts TEXT NOT NULL DEFAULT ''`)
    } catch (e) {
      // 列已存在
    }
  }

  static now(): string {
    const d = new Date()
    const p = (n: number): string => n < 10 ? '0' + n : '' + n
    return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())} ${p(d.getHours())}:${p(d.getMinutes())}:${p(d.getSeconds())}`
  }

  // ---------- 记录 ----------

  static rowToRecord(rs: relationalStore.ResultSet): RecordItem {
    const r = new RecordItem()
    r.id = rs.getLong(rs.getColumnIndex('id'))
    r.date = rs.getString(rs.getColumnIndex('date'))
    r.time = rs.getString(rs.getColumnIndex('time'))
    r.method = rs.getLong(rs.getColumnIndex('method'))
    r.toys = rs.getLong(rs.getColumnIndex('toys')) === 1
    r.acts = rs.getString(rs.getColumnIndex('acts'))
    r.durationMin = rs.getLong(rs.getColumnIndex('durationMin'))
    r.rating = rs.getLong(rs.getColumnIndex('rating'))
    r.partnerId = rs.getLong(rs.getColumnIndex('partnerId'))
    r.partnerName = rs.getString(rs.getColumnIndex('partnerName'))
    r.location = rs.getString(rs.getColumnIndex('location'))
    r.internal = rs.getLong(rs.getColumnIndex('internal'))
    r.protectedAct = rs.getLong(rs.getColumnIndex('protectedAct')) === 1
    r.note = rs.getString(rs.getColumnIndex('note'))
    r.created = rs.getString(rs.getColumnIndex('created'))
    r.updated = rs.getString(rs.getColumnIndex('updated'))
    return r
  }

  private static requireStore(): relationalStore.RdbStore {
    if (Db.store === null) {
      throw new Error('数据库尚未初始化，请先调用 Db.init()')
    }
    return Db.store
  }

  static async addRecord(r: RecordItem): Promise<void> {
    const s = Db.requireStore()
    const bucket: relationalStore.ValuesBucket = {
      'date': r.date, 'time': r.time, 'method': r.method,
      'toys': r.toys ? 1 : 0, 'acts': r.acts, 'durationMin': r.durationMin, 'rating': r.rating,
      'partnerId': r.partnerId, 'partnerName': r.partnerName,
      'location': r.location, 'internal': r.internal,
      'protectedAct': r.protectedAct ? 1 : 0, 'note': r.note,
      'created': r.created, 'updated': r.updated
    }
    await s.insert('records', bucket)
  }

  static async updateRecord(r: RecordItem): Promise<void> {
    const s = Db.requireStore()
    const bucket: relationalStore.ValuesBucket = {
      'date': r.date, 'time': r.time, 'method': r.method,
      'toys': r.toys ? 1 : 0, 'acts': r.acts, 'durationMin': r.durationMin, 'rating': r.rating,
      'partnerId': r.partnerId, 'partnerName': r.partnerName,
      'location': r.location, 'internal': r.internal,
      'protectedAct': r.protectedAct ? 1 : 0, 'note': r.note,
      'updated': Db.now()
    }
    const pred = new relationalStore.RdbPredicates('records')
    pred.equalTo('id', r.id)
    await s.update(bucket, pred)
  }

  static async deleteRecord(id: number): Promise<void> {
    const pred = new relationalStore.RdbPredicates('records')
    pred.equalTo('id', id)
    await Db.requireStore().delete(pred)
  }

  /** 恢复备份：单事务整体替换（保留原 id；不动 settings） */
  static async replaceAll(partners: Partner[], records: RecordItem[]): Promise<void> {
    const s = Db.requireStore()
    s.beginTransaction()
    try {
      await s.executeSql('DELETE FROM records')
      await s.executeSql('DELETE FROM partners')
      for (const p of partners) {
        const pb: relationalStore.ValuesBucket = {
          'id': p.id, 'name': p.name, 'archived': p.archived ? 1 : 0, 'created': p.created
        }
        await s.insert('partners', pb)
      }
      for (const r of records) {
        const rb: relationalStore.ValuesBucket = {
          'id': r.id, 'date': r.date, 'time': r.time, 'method': r.method,
          'toys': r.toys ? 1 : 0, 'acts': r.acts, 'durationMin': r.durationMin, 'rating': r.rating,
          'partnerId': r.partnerId, 'partnerName': r.partnerName,
          'location': r.location, 'internal': r.internal,
          'protectedAct': r.protectedAct ? 1 : 0, 'note': r.note,
          'created': r.created, 'updated': r.updated
        }
        await s.insert('records', rb)
      }
      s.commit()
    } catch (e) {
      s.rollBack()
      throw new Error('恢复备份失败，数据已回滚')
    }
  }

  /** 按日期倒序取全部记录 */
  static async listRecords(): Promise<RecordItem[]> {
    const pred = new relationalStore.RdbPredicates('records')
    pred.orderByDesc('date').orderByDesc('time').orderByDesc('id')
    const rs = await Db.requireStore().query(pred)
    const list: RecordItem[] = []
    while (rs.goToNextRow()) {
      list.push(Db.rowToRecord(rs))
    }
    rs.close()
    return list
  }

  /** 指定年月有记录的日期（去重） */
  static async monthDates(year: number, month: number): Promise<Set<string>> {
    const mm = month < 10 ? '0' + month : '' + month
    const pred = new relationalStore.RdbPredicates('records')
    pred.like('date', `${year}-${mm}-%`)
    const rs = await Db.requireStore().query(pred)
    const set = new Set<string>()
    while (rs.goToNextRow()) {
      set.add(rs.getString(rs.getColumnIndex('date')))
    }
    rs.close()
    return set
  }

  // ---------- 伴侣 ----------

  static async addPartner(name: string): Promise<void> {
    const bucket: relationalStore.ValuesBucket = { 'name': name, 'archived': 0, 'created': Db.now() }
    await Db.requireStore().insert('partners', bucket)
  }

  static async renamePartner(id: number, name: string): Promise<void> {
    const pred = new relationalStore.RdbPredicates('partners')
    pred.equalTo('id', id)
    const bucket: relationalStore.ValuesBucket = { 'name': name }
    await Db.requireStore().update(bucket, pred)
  }

  static async setPartnerArchived(id: number, archived: boolean): Promise<void> {
    const pred = new relationalStore.RdbPredicates('partners')
    pred.equalTo('id', id)
    const bucket: relationalStore.ValuesBucket = { 'archived': archived ? 1 : 0 }
    await Db.requireStore().update(bucket, pred)
  }

  static async listPartners(includeArchived: boolean): Promise<Partner[]> {
    const pred = new relationalStore.RdbPredicates('partners')
    if (!includeArchived) {
      pred.equalTo('archived', 0)
    }
    pred.orderByAsc('archived').orderByAsc('name')
    const rs = await Db.requireStore().query(pred)
    const list: Partner[] = []
    while (rs.goToNextRow()) {
      const p = new Partner()
      p.id = rs.getLong(rs.getColumnIndex('id'))
      p.name = rs.getString(rs.getColumnIndex('name'))
      p.archived = rs.getLong(rs.getColumnIndex('archived')) === 1
      p.created = rs.getString(rs.getColumnIndex('created'))
      list.push(p)
    }
    rs.close()
    return list
  }

  static async partnerCounts(): Promise<Map<number, number>> {
    const pred = new relationalStore.RdbPredicates('records')
    const rs = await Db.requireStore().query(pred)
    const map = new Map<number, number>()
    while (rs.goToNextRow()) {
      const pid = rs.getLong(rs.getColumnIndex('partnerId'))
      if (pid >= 0) {
        map.set(pid, (map.get(pid) ?? 0) + 1)
      }
    }
    rs.close()
    return map
  }

  // ---------- 设置 ----------

  static async getPref(key: string, def: string): Promise<string> {
    const pred = new relationalStore.RdbPredicates('settings')
    pred.equalTo('key', key)
    const rs = await Db.requireStore().query(pred)
    let v = def
    if (rs.goToFirstRow()) {
      v = rs.getString(rs.getColumnIndex('value'))
    }
    rs.close()
    return v
  }

  static async setPref(key: string, value: string): Promise<void> {
    const pred = new relationalStore.RdbPredicates('settings')
    pred.equalTo('key', key)
    const rows = await Db.requireStore().query(pred)
    const exists = rows.rowCount > 0
    rows.close()
    if (exists) {
      const bucket: relationalStore.ValuesBucket = { 'value': value }
      await Db.requireStore().update(bucket, pred)
    } else {
      const bucket: relationalStore.ValuesBucket = { 'key': key, 'value': value }
      await Db.requireStore().insert('settings', bucket)
    }
  }

  static async getLockEnabled(): Promise<boolean> {
    return (await Db.getPref(PrefKeys.lockEnabled, '0')) === '1'
  }
}
