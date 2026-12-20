import { cryptoFramework } from '@kit.CryptoArchitectureKit'
import { util } from '@kit.ArkTS'
import { RecordItem, Partner } from './RecordTypes'
import { Db } from './Db'

/**
 * 加密备份 / 恢复，文件格式与 Android 端字节级一致：
 *   MAGIC(7B "SDAILY1") | SALT(16B) | IV(12B) | AES-256-GCM 密文(末尾16B tag)
 *   PBKDF2-HMAC-SHA256 200000 次派生密钥；明文 JSON（schemaVersion=2）
 */

interface PartnerDto {
  id: number
  name: string
  note: string | null
  archived: boolean
  createdAt: number
}

interface RecordDto {
  id: number
  timeMs: number
  method: string
  acts: string | null
  durationMin: number | null
  rating: number | null
  partnerId: number | null
  location: string | null
  internalEjac: boolean | null
  protectionUsed: boolean | null
  usedToy: boolean | null
  note: string | null
  createdAt: number
  updatedAt: number
}

interface BackupJson {
  app: string
  schemaVersion: number
  exportedAt: number
  partners: PartnerDto[]
  records: RecordDto[]
}

export class BackupData {
  partners: Partner[] = []
  records: RecordItem[] = []
}

const MAGIC: string = 'SDAILY1'
const SALT_LEN: number = 16
const IV_LEN: number = 12
const TAG_LEN: number = 16
const ITERATIONS: number = 200000
const METHOD_NAMES: string[] = ['SEX', 'MASTURBATION', 'DREAM', 'OTHER']

export class BackupManager {

  // ---------- 时间/编码工具 ----------

  private static encoder: util.TextEncoder = new util.TextEncoder('utf-8')

  static pad2(n: number): string {
    return n < 10 ? '0' + n : '' + n
  }

  static fmtMs(ms: number): string {
    const d = new Date(ms)
    return `${d.getFullYear()}-${BackupManager.pad2(d.getMonth() + 1)}-${BackupManager.pad2(d.getDate())} ` +
      `${BackupManager.pad2(d.getHours())}:${BackupManager.pad2(d.getMinutes())}:${BackupManager.pad2(d.getSeconds())}`
  }

  static parseTime(s: string): number {
    // yyyy-MM-dd HH:mm:ss
    const datePart = s.substring(0, 10).split('-')
    const timePart = s.substring(11).split(':')
    const sec = timePart.length >= 3 ? parseInt(timePart[2]) : 0
    return new Date(parseInt(datePart[0]), parseInt(datePart[1]) - 1, parseInt(datePart[2]),
      parseInt(timePart[0]), parseInt(timePart[1]), sec).getTime()
  }

  private static concat(arrs: Uint8Array[]): Uint8Array {
    let total = 0
    for (const a of arrs) {
      total += a.length
    }
    const out = new Uint8Array(total)
    let pos = 0
    for (const a of arrs) {
      out.set(a, pos)
      pos += a.length
    }
    return out
  }

  // ---------- 加密原语 ----------

  private static deriveKey(password: string, salt: Uint8Array): cryptoFramework.SymKey {
    // PBKDF2-HMAC-SHA256，与 Android 端一致（200000 次，32 字节）
    const kdf = cryptoFramework.createKdf('PBKDF2|SHA256')
    const spec: cryptoFramework.PBKDF2Spec = {
      algName: 'PBKDF2',
      password: password,
      salt: salt,
      iterations: ITERATIONS,
      keySize: 32
    }
    const keyBlob = kdf.generateSecretSync(spec)
    const gen = cryptoFramework.createSymKeyGenerator('AES256')
    return gen.convertKeySync(keyBlob)
  }

  static encryptBytes(plain: Uint8Array, password: string): Uint8Array {
    return BackupManager.encryptWithMagic(plain, password, MAGIC)
  }

  /** 通用加密容器：magic 用于区分文件类型（备份 / Excel 导出） */
  static encryptWithMagic(plain: Uint8Array, password: string, magic: string): Uint8Array {
    const random = cryptoFramework.createRandom()
    const salt = random.generateRandomSync(SALT_LEN).data
    const iv = random.generateRandomSync(IV_LEN).data
    const key = BackupManager.deriveKey(password, salt)

    const cipher = cryptoFramework.createCipher('AES256|GCM|NoPadding')
    const spec: cryptoFramework.GcmParamsSpec = {
      algName: 'GcmParamsSpec',
      iv: { data: iv },
      aad: { data: new Uint8Array(0) },
      authTag: { data: new Uint8Array(TAG_LEN) }
    }
    cipher.initSync(cryptoFramework.CryptoMode.ENCRYPT_MODE, key, spec)
    // GCM 模式 doFinalSync 输出 = 密文本体 + 末尾 16 字节 tag
    const ctWithTag = cipher.doFinalSync({ data: plain }).data
    const magicBytes = BackupManager.encoder.encodeInto(magic)
    return BackupManager.concat([magicBytes, salt, iv, ctWithTag])
  }

  static decryptBytes(file: Uint8Array, password: string): Uint8Array {
    return BackupManager.decryptWithMagic(file, password, MAGIC)
  }

  static decryptWithMagic(file: Uint8Array, password: string, magic: string): Uint8Array {
    const headerLen = magic.length + SALT_LEN + IV_LEN
    if (file.length <= headerLen + TAG_LEN) {
      throw new Error('文件已损坏或不完整')
    }
    for (let i = 0; i < magic.length; i++) {
      if (file[i] !== magic.charCodeAt(i)) {
        throw new Error('文件格式不匹配')
      }
    }
    let pos = magic.length
    const salt = file.slice(pos, pos + SALT_LEN)
    pos += SALT_LEN
    const iv = file.slice(pos, pos + IV_LEN)
    pos += IV_LEN
    // 末尾 16 字节为 GCM tag，其余为密文本体
    const total = file.length - pos
    const tag = file.slice(file.length - TAG_LEN)
    const ct = file.slice(pos, pos + total - TAG_LEN)

    const key = BackupManager.deriveKey(password, salt)
    const decipher = cryptoFramework.createCipher('AES256|GCM|NoPadding')
    const spec: cryptoFramework.GcmParamsSpec = {
      algName: 'GcmParamsSpec',
      iv: { data: iv },
      aad: { data: new Uint8Array(0) },
      authTag: { data: tag }
    }
    decipher.initSync(cryptoFramework.CryptoMode.DECRYPT_MODE, key, spec)
    try {
      return decipher.doFinalSync({ data: ct }).data
    } catch (e) {
      // GCM 认证失败 = 口令错误或文件被篡改
      throw new Error('口令错误，无法解密')
    }
  }

  // ---------- 业务映射 ----------

  static async exportBytes(password: string): Promise<Uint8Array> {
    const partners = await Db.listPartners(true)
    const records = await Db.listRecords()

    const partnerDtos: PartnerDto[] = partners.map((p: Partner): PartnerDto => {
      return {
        id: p.id,
        name: p.name,
        note: null,
        archived: p.archived,
        createdAt: BackupManager.parseTime(p.created)
      }
    })
    const recordDtos: RecordDto[] = records.map((r: RecordItem): RecordDto => {
      const timeMs = BackupManager.parseTime(`${r.date} ${r.time}:00`)
      return {
        id: r.id,
        timeMs: timeMs,
        method: METHOD_NAMES[r.method] ?? 'OTHER',
        acts: r.acts !== '' ? r.acts : null,
        durationMin: r.durationMin > 0 ? r.durationMin : null,
        rating: r.rating > 0 ? r.rating : null,
        partnerId: r.partnerId >= 0 ? r.partnerId : null,
        location: r.location !== '' ? r.location : null,
        internalEjac: r.internal < 0 ? null : r.internal === 1,
        protectionUsed: r.protectedAct,
        usedToy: r.toys,
        note: r.note !== '' ? r.note : null,
        createdAt: BackupManager.parseTime(r.created),
        updatedAt: BackupManager.parseTime(r.updated)
      }
    })

    const payload: BackupJson = {
      app: 'Sdaily',
      schemaVersion: 2,
      exportedAt: Date.now(),
      partners: partnerDtos,
      records: recordDtos
    }
    const json = JSON.stringify(payload)
    return BackupManager.encryptBytes(BackupManager.encoder.encodeInto(json), password)
  }

  /** 仅解析，不写库（口令错误在此抛异常） */
  static parseBytes(file: Uint8Array, password: string): BackupData {
    const plain = BackupManager.decryptBytes(file, password)
    const text = new util.TextDecoder('utf-8').decodeToString(plain)
    const json = JSON.parse(text) as BackupJson
    if (json.app !== 'Sdaily') {
      throw new Error('不是有效的 Sdaily 备份文件')
    }
    const nameMap = new Map<string, number>()
    METHOD_NAMES.forEach((n: string, i: number) => {
      nameMap.set(n, i)
    })

    const data = new BackupData()
    const partnerDtos = json.partners ?? []
    for (const dto of partnerDtos) {
      const p = new Partner()
      p.id = dto.id
      p.name = dto.name
      p.archived = dto.archived === true
      p.created = BackupManager.fmtMs(dto.createdAt ?? Date.now())
      data.partners.push(p)
    }

    const recordDtos = json.records ?? []
    for (const dto of recordDtos) {
      const method = nameMap.get(dto.method)
      if (method === undefined) {
        continue
      }
      const r = new RecordItem()
      r.id = dto.id
      const d = new Date(dto.timeMs)
      r.date = `${d.getFullYear()}-${BackupManager.pad2(d.getMonth() + 1)}-${BackupManager.pad2(d.getDate())}`
      r.time = `${BackupManager.pad2(d.getHours())}:${BackupManager.pad2(d.getMinutes())}`
      r.method = method
      r.acts = dto.acts === null || dto.acts === undefined ? '' : dto.acts
      r.toys = dto.usedToy === true
      r.durationMin = dto.durationMin === null || dto.durationMin === undefined ? -1 : dto.durationMin
      r.rating = dto.rating === null || dto.rating === undefined ? 0 : dto.rating
      r.partnerId = dto.partnerId === null || dto.partnerId === undefined ? -1 : dto.partnerId
      r.partnerName = ''
      r.location = dto.location ?? ''
      r.internal = dto.internalEjac === null || dto.internalEjac === undefined ? -1 : (dto.internalEjac ? 1 : 0)
      r.protectedAct = dto.protectionUsed === true
      r.note = dto.note ?? ''
      r.created = BackupManager.fmtMs(dto.createdAt ?? dto.timeMs)
      r.updated = BackupManager.fmtMs(dto.updatedAt ?? dto.timeMs)
      data.records.push(r)
    }
    return data
  }

  /** 用户确认后事务覆盖 */
  static async apply(data: BackupData): Promise<void> {
    const nameById = new Map<number, string>()
    for (const p of data.partners) {
      nameById.set(p.id, p.name)
    }
    for (const r of data.records) {
      if (r.partnerId >= 0) {
        const nm = nameById.get(r.partnerId)
        if (nm !== undefined) {
          r.partnerName = nm
        }
      }
    }
    await Db.replaceAll(data.partners, data.records)
  }
}
