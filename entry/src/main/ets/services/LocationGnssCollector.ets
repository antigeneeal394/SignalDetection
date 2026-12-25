import { geoLocationManager } from '@kit.LocationKit';
import {
  createEmptyLocationState,
  GnssConstellation,
  LocationTabState,
  NmeaEntry,
  SatelliteInfo
} from '../model/SignalModels';

export type LocationUpdateHandler = (state: LocationTabState) => void;

/**
 * Pure offline HarmonyOS GNSS location, satellite constellation, and NMEA listener via @kit.LocationKit.
 */
export class LocationGnssCollector {
  private currentState: LocationTabState = createEmptyLocationState();
  private onUpdate: LocationUpdateHandler;
  private started: boolean = false;

  private readonly locationCallback: (loc: geoLocationManager.Location) => void =
    (loc: geoLocationManager.Location): void => {
      this.applyLocation(loc);
    };

  private readonly satelliteCallback: (status: geoLocationManager.SatelliteStatusInfo) => void =
    (status: geoLocationManager.SatelliteStatusInfo): void => {
      this.applySatellites(status);
    };

  private readonly nmeaCallback: (message: string) => void = (message: string): void => {
    const trimmed: string = message.trim();
    if (trimmed.length === 0) {
      return;
    }
    const nextEntry: NmeaEntry = { timestampMs: Date.now(), sentence: trimmed };
    let nextLogs: NmeaEntry[] = this.currentState.nmeaLogs.slice();
    nextLogs.push(nextEntry);
    if (nextLogs.length > 120) {
      nextLogs = nextLogs.slice(nextLogs.length - 120);
    }
    this.currentState = this.copyStateWithLogs(nextLogs);
    this.onUpdate(this.currentState);
  };

  constructor(onUpdate: LocationUpdateHandler) {
    this.onUpdate = onUpdate;
  }

  private checkLocationEnabled(): boolean {
    try {
      return geoLocationManager.isLocationEnabled();
    } catch (_err) {
      return false;
    }
  }

  start(): void {
    if (this.started) {
      return;
    }
    this.started = true;
    this.syncLocationServiceEnabled(true);

    try {
      const lastLoc: geoLocationManager.Location = geoLocationManager.getLastLocation();
      this.applyLocation(lastLoc);
    } catch (_err) {
      // No cached fix yet
    }

    try {
      const req: geoLocationManager.ContinuousLocationRequest = {
        interval: 2,
        locationScenario: geoLocationManager.UserActivityScenario.NAVIGATION
      };
      geoLocationManager.on('locationChange', req, this.locationCallback);
    } catch (_err) {
      // Permission or provider unavailable
    }

    try {
      geoLocationManager.on('satelliteStatusChange', this.satelliteCallback);
    } catch (_err) {
      // Satellite stream unavailable
    }

    try {
      geoLocationManager.on('nmeaMessage', this.nmeaCallback);
    } catch (_err) {
      // NMEA stream unavailable
    }
  }

  stop(): void {
    if (!this.started) {
      return;
    }
    this.started = false;
    try {
      geoLocationManager.off('locationChange', this.locationCallback);
    } catch (_err) {
      // Ignore unregister errors
    }
    try {
      geoLocationManager.off('satelliteStatusChange', this.satelliteCallback);
    } catch (_err) {
      // Ignore unregister errors
    }
    try {
      geoLocationManager.off('nmeaMessage', this.nmeaCallback);
    } catch (_err) {
      // Ignore unregister errors
    }
  }

  clearNmea(): void {
    this.currentState = this.copyStateWithLogs([]);
    this.onUpdate(this.currentState);
  }

  refreshLocationServiceEnabled(): void {
    this.syncLocationServiceEnabled(false);
  }

  private syncLocationServiceEnabled(forceEmit: boolean): void {
    const enabled: boolean = this.checkLocationEnabled();
    if (forceEmit || enabled !== this.currentState.locationServiceEnabled) {
      this.currentState = {
        coordinateType: this.currentState.coordinateType,
        longitude: this.currentState.longitude,
        latitude: this.currentState.latitude,
        provider: this.currentState.provider,
        accuracyMeters: this.currentState.accuracyMeters,
        altitudeMeters: this.currentState.altitudeMeters,
        bearingDeg: this.currentState.bearingDeg,
        speedMps: this.currentState.speedMps,
        gnssHardware: this.currentState.gnssHardware,
        fixTimestampMs: this.currentState.fixTimestampMs,
        locationServiceEnabled: enabled,
        satellites: this.currentState.satellites,
        nmeaLogs: this.currentState.nmeaLogs
      };
      this.onUpdate(this.currentState);
    }
  }

  private applyLocation(loc: geoLocationManager.Location): void {
    if (!Number.isFinite(loc.longitude) || !Number.isFinite(loc.latitude)) {
      return;
    }
    const accuracy: number | null = Number.isFinite(loc.accuracy) && loc.accuracy >= 0 ? loc.accuracy : null;
    const altitude: number | null = Number.isFinite(loc.altitude) ? loc.altitude : null;
    const bearing: number | null = Number.isFinite(loc.direction) ? loc.direction : null;
    const speed: number | null = Number.isFinite(loc.speed) && loc.speed >= 0 ? loc.speed : null;
    this.currentState = {
      coordinateType: 'WGS-84',
      longitude: loc.longitude,
      latitude: loc.latitude,
      provider: 'GNSS / 融合定位',
      accuracyMeters: accuracy,
      altitudeMeters: altitude,
      bearingDeg: bearing,
      speedMps: speed,
      gnssHardware: 'HarmonyOS GNSS',
      fixTimestampMs: loc.timeStamp > 0 ? loc.timeStamp : Date.now(),
      locationServiceEnabled: this.checkLocationEnabled(),
      satellites: this.currentState.satellites,
      nmeaLogs: this.currentState.nmeaLogs
    };
    this.onUpdate(this.currentState);
  }

  private applySatellites(status: geoLocationManager.SatelliteStatusInfo): void {
    const rawCount: number = status.satellitesNumber;
    const count: number = Number.isFinite(rawCount) ? Math.max(0, Math.min(256, Math.floor(rawCount))) : 0;
    const satIds: Array<number> = status.satelliteIds ?? [];
    const cn0s: Array<number> = status.carrierToNoiseDensitys ?? [];
    const alts: Array<number> = status.altitudes ?? [];
    const azims: Array<number> = status.azimuths ?? [];
    const freqs: Array<number> = status.carrierFrequencies ?? [];
    const list: SatelliteInfo[] = [];
    const constellations: Array<geoLocationManager.SatelliteConstellationCategory> | undefined =
      status.satelliteConstellation;
    const addInfos: Array<number> | undefined = status.satelliteAdditionalInfo;

    for (let i = 0; i < count; i++) {
      const rawSvid: number = i < satIds.length ? satIds[i] : 0;
      const svid: number = Number.isFinite(rawSvid) && rawSvid >= 0 ? Math.floor(rawSvid) : 0;
      const rawCn0: number = i < cn0s.length ? cn0s[i] : 0;
      const cn0: number = Number.isFinite(rawCn0) && rawCn0 >= 0 ? rawCn0 : 0;
      const rawElev: number = i < alts.length ? alts[i] : 0;
      const elev: number = Number.isFinite(rawElev) ? Math.max(-90, Math.min(90, rawElev)) : 0;
      const rawAzim: number = i < azims.length ? azims[i] : 0;
      const azim: number = Number.isFinite(rawAzim) ? ((rawAzim % 360) + 360) % 360 : 0;
      const rawFreqHz: number = i < freqs.length ? freqs[i] : 0;
      const freqMhz: number | null = Number.isFinite(rawFreqHz) && rawFreqHz > 0 ? rawFreqHz / 1000000 : null;

      let constellation: GnssConstellation = GnssConstellation.GPS;
      if (constellations !== undefined && i < constellations.length) {
        constellation = this.mapConstellation(Number(constellations[i]));
      } else {
        constellation = this.inferConstellationBySvid(svid);
      }

      const rawBits: number = addInfos !== undefined && i < addInfos.length ? addInfos[i] : 0;
      const bits: number = Number.isFinite(rawBits) ? rawBits : 0;
      const hasEphemeris: boolean = (bits & 1) !== 0;
      const hasAlmanac: boolean = (bits & 2) !== 0;
      const usedInFix: boolean = (bits & 4) !== 0;

      list.push({
        svid: svid,
        constellation: constellation,
        azimuthDeg: azim,
        elevationDeg: elev,
        cn0DbHz: cn0,
        carrierFrequencyMhz: freqMhz,
        hasAlmanac: hasAlmanac,
        hasEphemeris: hasEphemeris,
        usedInFix: usedInFix
      });
    }

    list.sort((a: SatelliteInfo, b: SatelliteInfo) => {
      if (a.usedInFix !== b.usedInFix) {
        return a.usedInFix ? -1 : 1;
      }
      if (a.constellation !== b.constellation) {
        return a.constellation.localeCompare(b.constellation);
      }
      return a.svid - b.svid;
    });

    this.currentState = {
      coordinateType: this.currentState.coordinateType,
      longitude: this.currentState.longitude,
      latitude: this.currentState.latitude,
      provider: this.currentState.provider,
      accuracyMeters: this.currentState.accuracyMeters,
      altitudeMeters: this.currentState.altitudeMeters,
      bearingDeg: this.currentState.bearingDeg,
      speedMps: this.currentState.speedMps,
      gnssHardware: this.currentState.gnssHardware,
      fixTimestampMs: this.currentState.fixTimestampMs,
      locationServiceEnabled: this.checkLocationEnabled(),
      satellites: list,
      nmeaLogs: this.currentState.nmeaLogs
    };
    this.onUpdate(this.currentState);
  }

  private copyStateWithLogs(logs: NmeaEntry[]): LocationTabState {
    return {
      coordinateType: this.currentState.coordinateType,
      longitude: this.currentState.longitude,
      latitude: this.currentState.latitude,
      provider: this.currentState.provider,
      accuracyMeters: this.currentState.accuracyMeters,
      altitudeMeters: this.currentState.altitudeMeters,
      bearingDeg: this.currentState.bearingDeg,
      speedMps: this.currentState.speedMps,
      gnssHardware: this.currentState.gnssHardware,
      fixTimestampMs: this.currentState.fixTimestampMs,
      locationServiceEnabled: this.currentState.locationServiceEnabled,
      satellites: this.currentState.satellites,
      nmeaLogs: logs
    };
  }

  private mapConstellation(code: number): GnssConstellation {
    switch (code) {
      case 1:
        return GnssConstellation.GPS;
      case 2:
        return GnssConstellation.SBAS;
      case 3:
        return GnssConstellation.GLONASS;
      case 4:
        return GnssConstellation.QZSS;
      case 5:
        return GnssConstellation.BEIDOU;
      case 6:
        return GnssConstellation.GALILEO;
      default:
        return GnssConstellation.OTHER;
    }
  }

  private inferConstellationBySvid(svid: number): GnssConstellation {
    if (svid >= 1 && svid <= 32) return GnssConstellation.GPS;
    if (svid >= 65 && svid <= 96) return GnssConstellation.GLONASS;
    if (svid >= 120 && svid <= 158) return GnssConstellation.SBAS;
    if (svid >= 193 && svid <= 200) return GnssConstellation.QZSS;
    if (svid >= 201 && svid <= 263) return GnssConstellation.BEIDOU;
    if (svid >= 301 && svid <= 336) return GnssConstellation.GALILEO;
    return GnssConstellation.OTHER;
  }
}
