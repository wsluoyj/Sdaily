/**
 * 版本更新记录：每次发版在此追加一条（关于页展示，最新在上）
 */
export class ChangelogEntry {
  version: string = ''
  date: string = ''
  items: string[] = []
}

function entry(version: string, date: string, items: string[]): ChangelogEntry {
  const e = new ChangelogEntry()
  e.version = version
  e.date = date
  e.items = items
  return e
}

export const CHANGELOG: ChangelogEntry[] = [
  entry('1.0.4', '2026-10-16', [
    '修复删除 / 编辑记录后首页列表与日历圆点不实时刷新的问题'
  ]),
  entry('1.0.3', '2026-10-15', [
    '修复实机无法开启指纹 / 面容应用锁的问题（验证等待不再被短超时打断）',
    '未录入生物特征时给出明确提示'
  ]),
  entry('1.0.2', '2026-10-09', [
    '启动页更换为晨光嫩芽健康励志插画，与护眼底色自然衔接',
    '修正应用图标 S 字母不居中',
    '新建性生活记录默认体内且已防护'
  ]),
  entry('1.0.1', '2026-10-08', [
    '记录支持修改日期与时间，默认当前时间',
    '关于页新增版本与更新记录',
    '统计页维度联动优化、实心饼图与近 3 时间段柱形图',
    '日历页选中态更醒目，圆点显示防护状态（体内无防护红/防护绿/其他青）',
    '沉浸式状态栏与导航栏，全新应用图标'
  ]),
  entry('1.0.0', '2026-10-08', [
    '首个版本：记录、统计、日历、我的',
    '伴侣档案管理（重命名、归档与恢复）',
    '加密备份 .mbak，与安卓端互通',
    '指纹 / 面容应用锁'
  ])
]
