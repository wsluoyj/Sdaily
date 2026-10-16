import { userAuth } from '@kit.UserAuthenticationKit'
import { BusinessError } from '@kit.BasicServicesKit'
import { common } from '@kit.AbilityKit'
import { Db } from './Db'

/**
 * 应用锁：指纹 / 面容（userAuth）。
 * 与安卓端一致，仅在冷启动与应用回前台时触发。
 *
 * 实机要点：
 * - 先用 getAvailableStatus 探测设备支持的类型与可信等级，无可用类型时快速失败，
 *   避免拉起一个永远不会有结果的系统弹窗；
 * - 验证过程中不设短超时（系统弹窗自带超时与取消回调），仅留 60 秒兜底，
 *   给用户足够时间完成指纹 / 面容识别；
 * - 失败时记录 lastCode（错误码），通过 failText 直接呈现，便于真机定位。
 */
export class AppLock {

  /** 上一次 verify 失败是否因为设备不可用（未录入 / 不支持），用于区分提示文案 */
  static lastUnavailable: boolean = false

  /** 上一次失败的错误码：userAuth result code / start 异常码 / 'timeout' */
  static lastCode: string = ''

  /** 探测单个类型支持的最高可信等级：0=不支持/未录入，1/2/3=ATL1/2/3（同步接口，失败抛 BusinessError） */
  private static probe(t: userAuth.UserAuthType): number {
    const levels: userAuth.AuthTrustLevel[] = [
      userAuth.AuthTrustLevel.ATL3,
      userAuth.AuthTrustLevel.ATL2,
      userAuth.AuthTrustLevel.ATL1
    ]
    for (let i = 0; i < levels.length; i++) {
      try {
        userAuth.getAvailableStatus(t, levels[i])
        return 3 - i
      } catch (e) {
        // 该等级不可用，继续探测更低等级
      }
    }
    return 0
  }

  /** 依据 lastCode 生成用户可读的失败原因 */
  static failText(short: boolean): string {
    if (AppLock.lastUnavailable) {
      return short ? '未检测到可用指纹或面容' : '未检测到可用指纹或面容，请先在系统设置中录入'
    }
    const c = AppLock.lastCode
    if (c === 'E401') {
      return short ? '参数校验失败' : '参数校验失败(E401)，请更新到最新版本重试'
    }
    if (c === '12500001') {
      return short ? '验证失败' : '验证失败，请重试'
    }
    if (c === '12500003') {
      return short ? '已取消' : '已取消验证'
    }
    if (c === '12500007') {
      return short ? '系统验证服务忙' : '系统验证服务忙，请稍后重试'
    }
    if (c === '12500008') {
      return short ? '验证已被锁定' : '生物验证已被锁定，请稍后重试'
    }
    if (c === '' || c === 'timeout') {
      return '验证未通过，请重试'
    }
    return short ? `验证未通过(${c})` : `验证未通过(码${c})，未开启`
  }

  /**
   * 拉起系统生物识别验证。
   * 成功 resolve(true)；未录入/不可用、用户取消或验证失败均 resolve(false)。
   * lastUnavailable 标记失败是否源于设备不可用，lastCode 记录具体错误码。
   */
  static verify(): Promise<boolean> {
    return new Promise((resolve: (ok: boolean) => void) => {
      let finished = false
      let apiRef: userAuth.UserAuthInstance | null = null
      let timer: number = -1
      const done = (ok: boolean, code: string = ''): void => {
        if (finished) {
          return
        }
        finished = true
        if (timer >= 0) {
          clearTimeout(timer)
        }
        if (!ok) {
          AppLock.lastCode = code
        }
        resolve(ok)
      }
      AppLock.lastUnavailable = false
      AppLock.lastCode = ''
      const types: userAuth.UserAuthType[] = []
      const lvls: number[] = []
      const lfp = AppLock.probe(userAuth.UserAuthType.FINGERPRINT)
      const lface = AppLock.probe(userAuth.UserAuthType.FACE)
      if (lfp > 0) {
        types.push(userAuth.UserAuthType.FINGERPRINT)
        lvls.push(lfp)
      }
      if (lface > 0) {
        types.push(userAuth.UserAuthType.FACE)
        lvls.push(lface)
      }
      if (types.length === 0) {
        // 设备不支持或未录入任何生物特征：快速失败，不拉系统弹窗
        AppLock.lastUnavailable = true
        done(false, 'none')
        return
      }
      // 取所有可用类型共同满足的最低可信等级，保证指纹/面容都能参与验证
      let min = 3
      for (const l of lvls) {
        if (l < min) {
          min = l
        }
      }
      const byLvl: userAuth.AuthTrustLevel[] = [
        userAuth.AuthTrustLevel.ATL1,
        userAuth.AuthTrustLevel.ATL2,
        userAuth.AuthTrustLevel.ATL3
      ]
      const level = (min >= 1 && min <= 3) ? byLvl[min - 1] : userAuth.AuthTrustLevel.ATL1
      // 兜底：正常流程由系统弹窗回调结束，这里防回调不触发的极端情况，并取消遗留会话避免占用验证服务
      timer = setTimeout(() => {
        try {
          apiRef?.cancel()
        } catch (e) {
          // 忽略取消异常
        }
        done(false, 'timeout')
      }, 60000)
      try {
        const authParam: userAuth.AuthParam = {
          challenge: new Uint8Array([0x53,0x64,0x61,0x69,0x6C,0x79,0x4C,0x6F,0x63,0x6B,0x32,0x30,0x32,0x36,0x31,0x30,0x31,0x37,0x53,0x64,0x61,0x69,0x6C,0x79,0x4C,0x6F,0x63,0x6B,0x32,0x30,0x32,0x36]),
          authType: types,
          authTrustLevel: level
        }
        const widgetParam: userAuth.WidgetParam = {
          title: '解锁 Sdaily 私迹',
          navigationButtonText: '取消',
          uiContext: Db.uiCtx as common.Context
        }
        const api = userAuth.getUserAuthInstance(authParam, widgetParam)
        apiRef = api
        api.on('result', {
          onResult(result: userAuth.AuthResultInfo) {
            const c = result.result
            if (c !== userAuth.UserAuthResultCode.SUCCESS) {
              console.error(`SdailyLock result code: ${c}`)
            }
            done(c === userAuth.UserAuthResultCode.SUCCESS, `${c}`)
          }
        })
        api.start()
      } catch (e) {
        console.error(`SdailyLock start failed: ${(e as BusinessError).code} ${(e as Error).message}`)
        done(false, `E${(e as BusinessError).code}`)
      }
    })
  }
}
