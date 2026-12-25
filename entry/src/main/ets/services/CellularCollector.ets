import { data, radio, sim } from '@kit.TelephonyKit';
import {
  createEmptyServingCell,
  createEmptySimSlot,
  ServingCellInfo,
  SignalSample,
  SimSlotState
} from '../model/SignalModels';

/**
 * Pure offline HarmonyOS dual-SIM cellular telemetry collector using public @kit.TelephonyKit APIs.
 */
export class CellularCollector {
  private static mapRadioTech(tech: number): string {
    switch (tech) {
      case 1:
        return 'GSM';
      case 2:
        return '1xRTT';
      case 3:
        return 'WCDMA';
      case 4:
        return 'HSPA';
      case 5:
        return 'HSPA+';
      case 6:
        return 'TD-SCDMA';
      case 7:
        return 'EVDO';
      case 8:
        return 'eHRPD';
      case 9:
        return 'LTE';
      case 10:
        return 'LTE-CA';
      case 11:
        return 'IWLAN';
      case 12:
        return '5G NR';
      default:
        return '未知';
    }
  }

  private static mapNetworkType(netType: number): string {
    switch (netType) {
      case 1:
        return 'GSM';
      case 2:
        return 'CDMA';
      case 3:
        return 'WCDMA';
      case 4:
        return 'TD-SCDMA';
      case 5:
        return 'LTE';
      case 6:
        return '5G NR';
      default:
        return '-';
    }
  }

  private static mapRegState(state: number): string {
    switch (state) {
      case 0:
        return '无服务';
      case 1:
        return '正常服务';
      case 2:
        return '仅紧急呼叫';
      case 3:
        return '射频已关闭';
      default:
        return '未注册';
    }
  }

  private static mapNsaState(nsa: number): string {
    switch (nsa) {
      case 1:
        return '不支持 NSA';
      case 2:
        return '未检测到 5G';
      case 3:
        return 'NSA 探测中';
      case 4:
        return 'NSA 待机';
      case 5:
        return '5G NSA';
      case 6:
        return '5G SA';
      default:
        return '-';
    }
  }

  async collectSlots(previousSlots: SimSlotState[]): Promise<SimSlotState[]> {
    const now: number = Date.now();
    let defaultDataSlot: number = -1;
    try {
      defaultDataSlot = await data.getDefaultCellularDataSlotId();
    } catch (_err) {
      try {
        defaultDataSlot = await radio.getPrimarySlotId();
      } catch (_err2) {
        defaultDataSlot = -1;
      }
    }

    const slotCount: number = 2;
    const results: SimSlotState[] = [];
    for (let slotIndex = 0; slotIndex < slotCount; slotIndex++) {
      const prev: SimSlotState = slotIndex < previousSlots.length
        ? previousSlots[slotIndex]
        : createEmptySimSlot(slotIndex);
      const updated: SimSlotState = await this.collectSingleSlot(slotIndex, defaultDataSlot, prev, now);
      results.push(updated);
    }
    return results;
  }

  private async collectSingleSlot(
    slotIndex: number,
    defaultDataSlot: number,
    prev: SimSlotState,
    now: number
  ): Promise<SimSlotState> {
    let hasCard: boolean = false;
    try {
      hasCard = await sim.hasSimCard(slotIndex);
    } catch (_err) {
      try {
        hasCard = await sim.isSimActive(slotIndex);
      } catch (_err2) {
        hasCard = false;
      }
    }

    if (!hasCard) {
      return createEmptySimSlot(slotIndex);
    }

    let carrierName: string = `卡槽 ${slotIndex + 1}`;
    let plmn: string = '';
    let isRoaming: boolean = false;
    let regStateLabel: string = '未注册';
    let dataNetType: string = '-';
    let cellType: string = '-';
    let nsaStatus: string = '-';
    let isCaActive: boolean = false;
    let rsrp: number | null = null;
    let signalLevel: number = 0;

    try {
      const spn: string = await sim.getSimSpn(slotIndex);
      if (spn.trim().length > 0) {
        carrierName = spn.trim();
      }
    } catch (_err) {
      // Fallback to network state operator name below
    }

    try {
      plmn = (await sim.getSimOperatorNumeric(slotIndex)).trim();
    } catch (_err) {
      plmn = '';
    }

    try {
      const netState: radio.NetworkState = await radio.getNetworkState(slotIndex);
      if (netState.longOperatorName && netState.longOperatorName.trim().length > 0) {
        carrierName = netState.longOperatorName.trim();
      } else if (netState.shortOperatorName && netState.shortOperatorName.trim().length > 0) {
        carrierName = netState.shortOperatorName.trim();
      }
      if (netState.plmnNumeric && netState.plmnNumeric.trim().length >= 5) {
        plmn = netState.plmnNumeric.trim();
      }
      isRoaming = Boolean(netState.isRoaming);
      regStateLabel = CellularCollector.mapRegState(Number(netState.regState));
      dataNetType = CellularCollector.mapRadioTech(Number(netState.cfgTech));
      nsaStatus = CellularCollector.mapNsaState(Number(netState.nsaState));
      isCaActive = Boolean(netState.isCaActive);
    } catch (_err) {
      // Network state unavailable
    }

    try {
      const signals: Array<radio.SignalInformation> = await radio.getSignalInformation(slotIndex);
      if (signals.length > 0) {
        let chosen: radio.SignalInformation = signals[0];
        let chosenScore: number = -1;
        for (let i = 0; i < signals.length; i++) {
          const sig: radio.SignalInformation = signals[i];
          const validDbm: boolean = Number.isFinite(sig.dBm) && sig.dBm < 0 && sig.dBm > -160;
          const sigType: number = Number(sig.signalType);
          const score: number = (validDbm ? 100 : 0) + (sigType === 6 ? 20 : (sigType === 5 ? 10 : 0));
          if (score > chosenScore) {
            chosenScore = score;
            chosen = sig;
          }
        }
        cellType = CellularCollector.mapNetworkType(Number(chosen.signalType));
        const rawLevel: number = Number(chosen.signalLevel);
        signalLevel = Number.isFinite(rawLevel) ? Math.max(0, Math.min(4, Math.floor(rawLevel))) : 0;
        if (Number.isFinite(chosen.dBm) && chosen.dBm < 0 && chosen.dBm > -160) {
          rsrp = chosen.dBm;
        }
      }
    } catch (_err) {
      // Signal info unavailable
    }

    if (cellType === '-' && dataNetType !== '-') {
      cellType = dataNetType;
    }

    const mcc: string = plmn.length >= 3 ? plmn.slice(0, 3) : '-';
    const mnc: string = plmn.length >= 5 ? plmn.slice(3) : '-';

    const serving: ServingCellInfo = createEmptyServingCell();
    serving.dataNetworkType = dataNetType;
    serving.cellType = cellType;
    serving.rsrp = rsrp;
    serving.signalLevel = signalLevel;
    serving.nsaStatus = nsaStatus;
    serving.isCaActive = isCaActive;
    serving.apiRestrictedHint = true;

    let nextHistory: SignalSample[] = prev.history.slice();
    if (rsrp !== null) {
      nextHistory.push({
        timestampMs: now,
        rsrp: rsrp,
        rsrq: null,
        sinr: null
      });
      if (nextHistory.length > 32) {
        nextHistory = nextHistory.slice(nextHistory.length - 32);
      }
    }

    return {
      slotIndex: slotIndex,
      hasSim: true,
      carrierName: carrierName,
      mcc: mcc,
      mnc: mnc,
      isRoaming: isRoaming,
      isDefaultData: slotIndex === defaultDataSlot,
      regStateLabel: regStateLabel,
      servingCell: serving,
      neighborCells: [],
      history: nextHistory
    };
  }
}
