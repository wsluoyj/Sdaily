import { reminderAgentManager } from '@kit.BackgroundTasksKit'
import { notificationManager } from '@kit.NotificationKit'
import { common } from '@kit.AbilityKit'
import { Db } from './Db'
import { PrefKeys } from './RecordTypes'

/**
 * 每日记录提醒：reminderAgentManager 日历型循环提醒（精确 RTC，应用退出也可触发）。
 */
export class ReminderSvc {
  static readonly ID_KEY: string = 'reminder_id'

  static pad(n: number): string {
    return n < 10 ? '0' + n : '' + n
  }

  /** 设置每天 hour:minute 的提醒（会先取消旧的）；首次使用需用户允许通知 */
  static async setDaily(hour: number, minute: number, ctx: common.UIAbilityContext): Promise<number> {
    // 提醒以通知形式下发，必须先获得通知授权
    await notificationManager.requestEnableNotification(ctx)
    await ReminderSvc.cancelInternal()

    // 基准时间：今天此刻之后则为今天，否则明天（避免立即响铃）
    const base = new Date()
    base.setSeconds(0)
    base.setMilliseconds(0)
    base.setHours(hour, minute, 0, 0)
    if (base.getTime() <= Date.now()) {
      base.setDate(base.getDate() + 1)
    }

    const months: number[] = []
    for (let m = 1; m <= 12; m++) {
      months.push(m)
    }
    const days: number[] = []
    for (let d = 1; d <= 31; d++) {
      days.push(d)
    }

    const req: reminderAgentManager.ReminderRequestCalendar = {
      reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_CALENDAR,
      dateTime: {
        year: base.getFullYear(),
        month: base.getMonth() + 1,
        day: base.getDate(),
        hour: hour,
        minute: minute,
        second: 0
      },
      repeatMonths: months,
      repeatDays: days,
      title: 'Sdaily 私迹',
      content: '今天还没有记录，别忘了记录一下哦',
      notificationId: 1001,
      actionButton: [
        { title: '知道了', type: reminderAgentManager.ActionButtonType.ACTION_BUTTON_TYPE_CLOSE }
      ]
    }
    const id = await reminderAgentManager.publishReminder(req)
    await Db.setPref(ReminderSvc.ID_KEY, String(id))
    await Db.setPref(PrefKeys.reminderTime, `${ReminderSvc.pad(hour)}:${ReminderSvc.pad(minute)}`)
    await Db.setPref(PrefKeys.reminderEnabled, '1')
    return id
  }

  static async cancel(): Promise<void> {
    await ReminderSvc.cancelInternal()
    await Db.setPref(PrefKeys.reminderEnabled, '0')
  }

  private static async cancelInternal(): Promise<void> {
    const saved = await Db.getPref(ReminderSvc.ID_KEY, '')
    if (saved !== '') {
      try {
        await reminderAgentManager.cancelReminder(parseInt(saved))
      } catch (e) {
        // 已不存在则忽略
      }
      await Db.setPref(ReminderSvc.ID_KEY, '')
      return
    }
    try {
      // ReminderRequest 不携带 reminderId，兜底直接取消本应用全部提醒
      await reminderAgentManager.cancelAllReminders()
    } catch (e) {
      // 无提醒时忽略
    }
  }
}
