import { util } from '@kit.ArkTS'
import { zlib } from '@kit.BasicServicesKit'
import { fileIo as fs } from '@kit.CoreFileKit'
import { RecordItem, Partner, actNames, actsFromNames } from './RecordTypes'
import { Db } from './Db'
import { BackupManager, BackupData } from './BackupManager'

/**
 * Excel(.xlsx) 导出 / 导入
 * - 导出为标准 xlsx（ZIP + OOXML，单元格使用 inlineStr，Excel/WPS 均可直接打开）
 * - 可选密码加密：SDXLS01(7B) | SALT(16B) | IV(12B) | AES-256-GCM 密文(末尾16B tag)
 * - 导入支持明文 .xlsx 与上述加密文件
 */

interface ZipEntry {
  name: string
  data: Uint8Array
}

const XLSX_MAGIC: string = 'SDXLS01'

const HEADERS: string[] = [
  '日期', '时间', '方式', '行为', '使用器具', '时长(分钟)', '满意度', '伴侣', '地点', '内射', '防护', '备注', '创建时间', '更新时间'
]

const METHOD_TEXT: string[] = ['性生活', '自慰', '春梦', '其他']

class ByteWriter {
  private buf: Uint8Array
  private len: number = 0

  constructor(size: number) {
    this.buf = new Uint8Array(size)
  }

  u16(v: number): void {
    this.buf[this.len] = v & 0xFF
    this.buf[this.len + 1] = (v >>> 8) & 0xFF
    this.len += 2
  }

  u32(v: number): void {
    this.buf[this.len] = v & 0xFF
    this.buf[this.len + 1] = (v >>> 8) & 0xFF
    this.buf[this.len + 2] = (v >>> 16) & 0xFF
    this.buf[this.len + 3] = (v >>> 24) & 0xFF
    this.len += 4
  }

  write(a: Uint8Array): void {
    this.buf.set(a, this.len)
    this.len += a.length
  }

  get length(): number {
    return this.len
  }

  array(): Uint8Array {
    return this.buf.slice(0, this.len)
  }
}

export class ExcelManager {

  private static encoder: util.TextEncoder = new util.TextEncoder('utf-8')
  private static crcTable: Int32Array | null = null

  // ---------- 基础工具 ----------

  private static utf8(s: string): Uint8Array {
    return ExcelManager.encoder.encodeInto(s)
  }

  static isEncrypted(file: Uint8Array): boolean {
    if (file.length < XLSX_MAGIC.length) {
      return false
    }
    for (let i = 0; i < XLSX_MAGIC.length; i++) {
      if (file[i] !== XLSX_MAGIC.charCodeAt(i)) {
        return false
      }
    }
    return true
  }

  private static xmlEscape(s: string): string {
    let out = s
    out = out.replace(/&/g, '&amp;')
    out = out.replace(/</g, '&lt;')
    out = out.replace(/>/g, '&gt;')
    out = out.replace(/"/g, '&quot;')
    return out
  }

  private static xmlUnescape(s: string): string {
    let out = s
    out = out.replace(/&#x([0-9a-fA-F]+);/g, (m: string, h: string): string => {
      return String.fromCharCode(parseInt(h, 16))
    })
    out = out.replace(/&#(\d+);/g, (m: string, d: string): string => {
      return String.fromCharCode(parseInt(d, 10))
    })
    out = out.replace(/&lt;/g, '<')
    out = out.replace(/&gt;/g, '>')
    out = out.replace(/&quot;/g, '"')
    out = out.replace(/&apos;/g, "'")
    out = out.replace(/&amp;/g, '&')
    return out
  }

  private static crc32(data: Uint8Array): number {
    if (ExcelManager.crcTable === null) {
      const t = new Int32Array(256)
      for (let n = 0; n < 256; n++) {
        let c = n
        for (let k = 0; k < 8; k++) {
          c = (c & 1) !== 0 ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1)
        }
        t[n] = c
      }
      ExcelManager.crcTable = t
    }
    const t = ExcelManager.crcTable
    let crc = -1
    for (let i = 0; i < data.length; i++) {
      crc = t[(crc ^ data[i]) & 0xFF] ^ (crc >>> 8)
    }
    return (crc ^ -1) >>> 0
  }

  /** 生成 ZIP（store 不压缩，xlsx 允许） */
  private static zipStore(entries: ZipEntry[]): Uint8Array {
    let total = 22
    for (const e of entries) {
      const nameLen = ExcelManager.utf8(e.name).length
      total += 30 + nameLen + e.data.length + 46 + nameLen
    }
    const w = new ByteWriter(total)
    const offsets: number[] = []
    for (const e of entries) {
      const nameBytes = ExcelManager.utf8(e.name)
      const crc = ExcelManager.crc32(e.data)
      offsets.push(w.length)
      w.u32(0x04034b50)
      w.u16(20)
      w.u16(0x0800)
      w.u16(0)
      w.u16(0)
      w.u16(0)
      w.u32(crc)
      w.u32(e.data.length)
      w.u32(e.data.length)
      w.u16(nameBytes.length)
      w.u16(0)
      w.write(nameBytes)
      w.write(e.data)
    }
    const cdStart = w.length
    for (let i = 0; i < entries.length; i++) {
      const e = entries[i]
      const nameBytes = ExcelManager.utf8(e.name)
      const crc = ExcelManager.crc32(e.data)
      w.u32(0x02014b50)
      w.u16(20)
      w.u16(20)
      w.u16(0x0800)
      w.u16(0)
      w.u16(0)
      w.u16(0)
      w.u32(crc)
      w.u32(e.data.length)
      w.u32(e.data.length)
      w.u16(nameBytes.length)
      w.u16(0)
      w.u16(0)
      w.u16(0)
      w.u16(0)
      w.u32(0)
      w.u32(offsets[i])
      w.write(nameBytes)
    }
    const cdSize = w.length - cdStart
    w.u32(0x06054b50)
    w.u16(0)
    w.u16(0)
    w.u16(entries.length)
    w.u16(entries.length)
    w.u32(cdSize)
    w.u32(cdStart)
    w.u16(0)
    return w.array()
  }

  // ---------- 生成 xlsx ----------

  /** 列号转字母（0 -> A, 26 -> AA） */
  private static colName(idx: number): string {
    let n = idx + 1
    let s = ''
    while (n > 0) {
      const r = (n - 1) % 26
      s = String.fromCharCode(65 + r) + s
      n = Math.floor((n - 1) / 26)
    }
    return s
  }

  private static buildSheetXml(rows: string[][]): string {
    let body = ''
    for (let ri = 0; ri < rows.length; ri++) {
      const row = rows[ri]
      body += `<row r="${ri + 1}">`
      for (let ci = 0; ci < row.length; ci++) {
        const ref = `${ExcelManager.colName(ci)}${ri + 1}`
        body += `<c r="${ref}" t="inlineStr"><is><t xml:space="preserve">${ExcelManager.xmlEscape(row[ci])}</t></is></c>`
      }
      body += '</row>'
    }
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' +
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">' +
      '<sheetData>' + body + '</sheetData></worksheet>'
  }

  private static buildXlsx(rows: string[][]): Uint8Array {
    const contentTypes = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' +
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">' +
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>' +
      '<Default Extension="xml" ContentType="application/xml"/>' +
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>' +
      '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>' +
      '</Types>'
    const rootRels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' +
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">' +
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>' +
      '</Relationships>'
    const workbook = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' +
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" ' +
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">' +
      '<sheets><sheet name="记录" sheetId="1" r:id="rId1"/></sheets></workbook>'
    const wbRels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' +
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">' +
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>' +
      '</Relationships>'

    const entries: ZipEntry[] = [
      { name: '[Content_Types].xml', data: ExcelManager.utf8(contentTypes) },
      { name: '_rels/.rels', data: ExcelManager.utf8(rootRels) },
      { name: 'xl/workbook.xml', data: ExcelManager.utf8(workbook) },
      { name: 'xl/_rels/workbook.xml.rels', data: ExcelManager.utf8(wbRels) },
      { name: 'xl/worksheets/sheet1.xml', data: ExcelManager.utf8(ExcelManager.buildSheetXml(rows)) }
    ]
    return ExcelManager.zipStore(entries)
  }

  // ---------- 导出 ----------

  private static yesNo(b: boolean): string {
    return b ? '是' : '否'
  }

  static async exportBytes(password: string): Promise<Uint8Array> {
    const records = await Db.listRecords()
    const rows: string[][] = []
    rows.push(HEADERS)
    for (const r of records) {
      rows.push([
        r.date,
        r.time,
        METHOD_TEXT[r.method] ?? '其他',
        actNames(r.acts).join('、'),
        ExcelManager.yesNo(r.toys),
        r.durationMin > 0 ? `${r.durationMin}` : '',
        r.rating > 0 ? `${r.rating}` : '',
        r.partnerName,
        r.location,
        r.internal < 0 ? '' : ExcelManager.yesNo(r.internal === 1),
        ExcelManager.yesNo(r.protectedAct),
        r.note,
        r.created,
        r.updated
      ])
    }
    const xlsx = ExcelManager.buildXlsx(rows)
    if (password === '') {
      return xlsx
    }
    return BackupManager.encryptWithMagic(xlsx, password, XLSX_MAGIC)
  }

  static decryptBytes(file: Uint8Array, password: string): Uint8Array {
    return BackupManager.decryptWithMagic(file, password, XLSX_MAGIC)
  }

  // ---------- 解析 xlsx ----------

  /** 列字母转索引（A->0, AA->26） */
  private static colIndex(ref: string): number {
    let i = 0
    let n = 0
    while (i < ref.length) {
      const c = ref.charCodeAt(i)
      if (c < 65 || c > 90) {
        break
      }
      n = n * 26 + (c - 64)
      i++
    }
    return n - 1
  }

  private static extractRowValues(xml: string, shared: string[]): string[] {
    const out: string[] = []
    const cellRe = /<c\b([^>]*)>([\s\S]*?)<\/c>|<c\b([^>]*)\/>/g
    let m = cellRe.exec(xml)
    while (m !== null) {
      const attrs = m[1] !== undefined ? m[1] : (m[3] !== undefined ? m[3] : '')
      const inner = m[2] !== undefined ? m[2] : ''
      const rMatch = /r="([A-Z]+)\d+"/.exec(attrs)
      const idx = rMatch !== null ? ExcelManager.colIndex(rMatch[1]) : out.length
      const tMatch = /t="([^"]+)"/.exec(attrs)
      const t = tMatch !== null ? tMatch[1] : 'n'
      let val = ''
      if (t === 'inlineStr') {
        const isMatch = /<is>([\s\S]*?)<\/is>/.exec(inner)
        val = isMatch !== null ? ExcelManager.joinTexts(isMatch[1]) : ''
      } else {
        const vMatch = /<v>([\s\S]*?)<\/v>/.exec(inner)
        const raw = vMatch !== null ? vMatch[1] : ''
        if (t === 's') {
          const si = parseInt(raw, 10)
          val = (!isNaN(si) && si >= 0 && si < shared.length) ? shared[si] : ''
        } else {
          val = raw
        }
      }
      while (out.length < idx) {
        out.push('')
      }
      out[idx] = ExcelManager.xmlUnescape(val)
      m = cellRe.exec(xml)
    }
    return out
  }

  /** 拼接 <is> 或 <si> 内所有 <t> 文本（富文本分片） */
  private static joinTexts(fragment: string): string {
    let text = ''
    const tRe = /<t\b[^>]*>([\s\S]*?)<\/t>/g
    let m = tRe.exec(fragment)
    while (m !== null) {
      text += m[1]
      m = tRe.exec(fragment)
    }
    return text
  }

  private static parseSharedStrings(xml: string): string[] {
    const list: string[] = []
    const siRe = /<si>([\s\S]*?)<\/si>/g
    let m = siRe.exec(xml)
    while (m !== null) {
      list.push(ExcelManager.xmlUnescape(ExcelManager.joinTexts(m[1])))
      m = siRe.exec(xml)
    }
    return list
  }

  private static parseSheet(xml: string, shared: string[]): string[][] {
    const rows: string[][] = []
    const rowRe = /<row\b[^>]*>([\s\S]*?)<\/row>/g
    let m = rowRe.exec(xml)
    while (m !== null) {
      rows.push(ExcelManager.extractRowValues(m[1], shared))
      m = rowRe.exec(xml)
    }
    return rows
  }

  /** 解压 xlsx 并读取第一个工作表（需要缓存目录） */
  private static async readSheetRows(xlsx: Uint8Array): Promise<string[][]> {
    const ctx = Db.uiCtx
    if (ctx === null) {
      throw new Error('应用上下文未就绪')
    }
    const stamp = `${Date.now()}`
    const zipPath = `${ctx.cacheDir}/sdaily-xlsx-${stamp}.zip`
    const outDir = `${ctx.cacheDir}/sdaily-xlsx-${stamp}`
    const f = fs.openSync(zipPath, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC)
    fs.writeSync(f.fd, xlsx.buffer as ArrayBuffer)
    fs.closeSync(f)
    try {
      fs.mkdirSync(outDir)
      await zlib.decompressFile(zipPath, outDir)
      const sheetPath = `${outDir}/xl/worksheets/sheet1.xml`
      const sheetXml = fs.readTextSync(sheetPath)
      let shared: string[] = []
      const sharedPath = `${outDir}/xl/sharedStrings.xml`
      if (fs.accessSync(sharedPath)) {
        shared = ExcelManager.parseSharedStrings(fs.readTextSync(sharedPath))
      }
      return ExcelManager.parseSheet(sheetXml, shared)
    } finally {
      try {
        fs.rmdirSync(outDir)
      } catch (e) {
        // 清理失败不影响结果
      }
      try {
        fs.unlinkSync(zipPath)
      } catch (e) {
        // 清理失败不影响结果
      }
    }
  }

  // ---------- 导入 ----------

  private static methodFromText(s: string): number {
    if (s.startsWith('性生活')) {
      return 0
    }
    if (s.startsWith('自慰')) {
      return 1
    }
    if (s.startsWith('春梦')) {
      return 2
    }
    if (s.startsWith('其他')) {
      return 3
    }
    const n = parseInt(s, 10)
    return (!isNaN(n) && n >= 0 && n <= 3) ? n : 3
  }

  private static boolFromText(s: string): boolean {
    const v = s.trim()
    return v === '是' || v === 'true' || v === 'TRUE' || v === '1' || v === '有'
  }

  private static normDate(s: string): string {
    const v = s.trim().replace(/\//g, '-')
    const parts = v.split('-')
    if (parts.length === 3) {
      const y = parseInt(parts[0], 10)
      const m = parseInt(parts[1], 10)
      const d = parseInt(parts[2], 10)
      if (!isNaN(y) && !isNaN(m) && !isNaN(d)) {
        const p = (n: number): string => n < 10 ? '0' + n : '' + n
        return `${y}-${p(m)}-${p(d)}`
      }
    }
    return v
  }

  private static normTime(s: string): string {
    let v = s.trim()
    // Excel 时间可能被解析成小数（一天的比例）
    if (v !== '' && !v.includes(':')) {
      const f = parseFloat(v)
      if (!isNaN(f) && f >= 0 && f < 1) {
        const total = Math.round(f * 24 * 60)
        const p = (n: number): string => n < 10 ? '0' + n : '' + n
        return `${p(Math.floor(total / 60))}:${p(total % 60)}`
      }
    }
    const parts = v.split(':')
    if (parts.length >= 2) {
      const p = (n: number): string => n < 10 ? '0' + n : '' + n
      return `${p(parseInt(parts[0], 10) || 0)}:${p(parseInt(parts[1], 10) || 0)}`
    }
    return v
  }

  /** 解析为 BackupData（用于预览与覆盖恢复） */
  static async parseBytes(file: Uint8Array, password: string): Promise<BackupData> {
    let plain = file
    if (ExcelManager.isEncrypted(file)) {
      if (password === '') {
        throw new Error('该文件已加密，请输入密码')
      }
      plain = ExcelManager.decryptBytes(file, password)
    }
    const rows = await ExcelManager.readSheetRows(plain)
    if (rows.length < 1) {
      throw new Error('表格内容为空')
    }
    // 表头定位
    const header = rows[0]
    const idx = new Map<string, number>()
    for (let i = 0; i < header.length; i++) {
      idx.set(header[i].trim(), i)
    }
    const col = (name: string): number => {
      const v = idx.get(name)
      return v === undefined ? -1 : v
    }
    const cDate = col('日期')
    const cTime = col('时间')
    const cMethod = col('方式')
    if (cDate < 0 || cTime < 0 || cMethod < 0) {
      throw new Error('表格缺少「日期/时间/方式」列，请使用本应用导出的表格')
    }
    const cToys = col('使用器具')
    const cActs = col('行为')
    const cDur = col('时长(分钟)')
    const cRating = col('满意度')
    const cPartner = col('伴侣')
    const cLoc = col('地点')
    const cInternal = col('内射')
    const cProtected = col('防护')
    const cNote = col('备注')
    const cCreated = col('创建时间')
    const cUpdated = col('更新时间')

    const data = new BackupData()
    const partnerIds = new Map<string, number>()
    const now = Db.now()

    for (let ri = 1; ri < rows.length; ri++) {
      const row = rows[ri]
      const cell = (ci: number): string => {
        if (ci < 0 || ci >= row.length) {
          return ''
        }
        return row[ci].trim()
      }
      const date = ExcelManager.normDate(cell(cDate))
      const time = ExcelManager.normTime(cell(cTime))
      if (date === '' || time === '') {
        continue
      }
      const r = new RecordItem()
      r.date = date
      r.time = time
      const methodText = cell(cMethod)
      r.method = ExcelManager.methodFromText(methodText)
      r.toys = r.method === 1 && (ExcelManager.boolFromText(cell(cToys)) || methodText.includes('器具'))
      r.acts = r.method === 0 ? actsFromNames(cell(cActs)) : ''
      const durText = cell(cDur)
      const dur = parseInt(durText, 10)
      r.durationMin = isNaN(dur) ? -1 : dur
      const ratingText = cell(cRating)
      const rating = parseInt(ratingText, 10)
      r.rating = isNaN(rating) ? 0 : Math.max(0, Math.min(5, rating))
      r.location = cell(cLoc)
      const internalText = cell(cInternal)
      r.internal = internalText === '' ? -1 : (ExcelManager.boolFromText(internalText) ? 1 : 0)
      r.protectedAct = ExcelManager.boolFromText(cell(cProtected))
      r.note = cell(cNote)
      r.created = cell(cCreated) !== '' ? cell(cCreated) : `${date} ${time}:00`
      r.updated = cell(cUpdated) !== '' ? cell(cUpdated) : r.created

      const pname = cell(cPartner)
      r.partnerName = pname
      if (pname !== '') {
        const key = pname.replace('（已归档）', '')
        let pid = partnerIds.get(key)
        if (pid === undefined) {
          pid = data.partners.length + 1
          partnerIds.set(key, pid)
          const p = new Partner()
          p.id = pid
          p.name = key
          p.archived = pname.includes('（已归档）')
          p.created = now
          data.partners.push(p)
        }
        r.partnerId = pid
      } else {
        r.partnerId = -1
      }
      // 分配唯一 id：导入后整体替换写入，id 重复会触发主键冲突
      r.id = data.records.length + 1
      data.records.push(r)
    }
    return data
  }
}
