import { userAuth } from '@kit.UserAuthenticationKit'
import { BusinessError } from '@kit.BasicServicesKit'

/**
 * 应用锁：指纹 / 面容（userAuth）。
 * 与安卓端一致，仅在冷启动与应用回前台时触发。
 *
 * 实机要点：
 * - 先用 getAvailableStatus 探测设备支持的类型与可信等级，无可用类型时快速失败，
 *   避免拉起一个永远不会有结果的系统弹窗；
 * - 验证过程中不设短超时（系统弹窗自带超时与取消回调），仅留 60 秒兜底，
 *   给用户足够时间完成指纹 / 面容识别。
 */
export class AppLock {

  /** 上一次 verify 失败是否因为设备不可用（未录入 / 不支持），用于区分提示文案 */
  static lastUnavailable: boolean = false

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

  /**
   * 拉起系统生物识别验证。
   * 成功 resolve(true)；未录入/不可用、用户取消或验证失败均 resolve(false)。
   * lastUnavailable 标记失败是否源于设备不可用。
   */
  static verify(): Promise<boolean> {
    return new Promise((resolve: (ok: boolean) => void) => {
      let finished = false
      const done = (ok: boolean): void => {
        if (finished) {
          return
        }
        finished = true
        resolve(ok)
      }
      AppLock.lastUnavailable = false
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
        done(false)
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
      // 兜底：正常流程由系统弹窗回调结束，这里仅防回调不触发的极端情况
      setTimeout(() => done(false), 60000)
      try {
        const authParam: userAuth.AuthParam = {
          challenge: new Uint8Array(0),
          authType: types,
          authTrustLevel: level
        }
        const widgetParam: userAuth.WidgetParam = {
          title: '解锁 Sdaily 私迹',
          navigationButtonText: '取消'
        }
        const api = userAuth.getUserAuthInstance(authParam, widgetParam)
        api.on('result', {
          onResult(result: userAuth.AuthResultInfo) {
            if (result.result !== userAuth.UserAuthResultCode.SUCCESS) {
              console.error(`SdailyLock result code: ${result.result}`)
            }
            done(result.result === userAuth.UserAuthResultCode.SUCCESS)
          }
        })
        api.start()
      } catch (e) {
        console.error(`SdailyLock start failed: ${(e as BusinessError).code} ${(e as Error).message}`)
        done(false)
      }
    })
  }
}
