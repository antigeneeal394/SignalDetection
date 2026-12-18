package com.signaldetection.app.data.collector

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.location.GnssStatus
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.location.OnNmeaMessageListener
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import androidx.core.content.ContextCompat
import com.signaldetection.app.data.model.GnssConstellation
import com.signaldetection.app.data.model.LocationTabState
import com.signaldetection.app.data.model.NmeaEntry
import com.signaldetection.app.data.model.SatelliteInfo
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update

/**
 * Pure offline GNSS / Location / NMEA collector using Android LocationManager.
 */
class LocationGnssCollector(private val context: Context) {

    private val locationManager =
        context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
    private val mainHandler = Handler(Looper.getMainLooper())

    private val _state = MutableStateFlow(
        LocationTabState(
            gnssHardware = readGnssHardwareName(),
            locationServiceEnabled = isLocationEnabled()
        )
    )
    val state: StateFlow<LocationTabState> = _state.asStateFlow()

    private var isStarted = false

    private val locationListener = object : LocationListener {
        override fun onLocationChanged(location: Location) {
            applyLocation(location)
        }

        @Deprecated("Deprecated in Java")
        override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) = Unit
        override fun onProviderEnabled(provider: String) {
            _state.update { it.copy(locationServiceEnabled = isLocationEnabled()) }
        }

        override fun onProviderDisabled(provider: String) {
            _state.update { it.copy(locationServiceEnabled = isLocationEnabled()) }
        }
    }

    private val gnssStatusCallback = object : GnssStatus.Callback() {
        override fun onSatelliteStatusChanged(status: GnssStatus) {
            val count = status.satelliteCount
            val list = ArrayList<SatelliteInfo>(count)
            for (i in 0 until count) {
                val freqMhz = if (status.hasCarrierFrequencyHz(i)) {
                    status.getCarrierFrequencyHz(i) / 1_000_000f
                } else {
                    null
                }
                list.add(
                    SatelliteInfo(
                        svid = status.getSvid(i),
                        constellation = mapConstellation(status.getConstellationType(i)),
                        azimuthDeg = status.getAzimuthDegrees(i),
                        elevationDeg = status.getElevationDegrees(i),
                        cn0DbHz = status.getCn0DbHz(i),
                        carrierFrequencyMhz = freqMhz,
                        hasAlmanac = status.hasAlmanacData(i),
                        hasEphemeris = status.hasEphemerisData(i),
                        usedInFix = status.usedInFix(i)
                    )
                )
            }
            val sorted = list.sortedWith(
                compareByDescending<SatelliteInfo> { it.usedInFix }
                    .thenBy { it.constellation.ordinal }
                    .thenBy { it.svid }
            )
            _state.update { it.copy(satellites = sorted) }
        }
    }

    private val nmeaListener = OnNmeaMessageListener { message, timestamp ->
        val trimmed = message.trim()
        if (trimmed.isEmpty()) return@OnNmeaMessageListener
        _state.update { current ->
            val updated = (current.nmeaLogs + NmeaEntry(timestamp, trimmed)).takeLast(120)
            current.copy(nmeaLogs = updated)
        }
    }

    @SuppressLint("MissingPermission")
    fun start() {
        if (isStarted) return
        val lm = locationManager ?: return
        val hasFine = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.ACCESS_FINE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
        if (!hasFine) return

        isStarted = true
        _state.update {
            it.copy(
                gnssHardware = readGnssHardwareName(),
                locationServiceEnabled = isLocationEnabled()
            )
        }

        // Seed with last known location immediately
        val lastGps = runCatching { lm.getLastKnownLocation(LocationManager.GPS_PROVIDER) }.getOrNull()
        val lastNet = runCatching { lm.getLastKnownLocation(LocationManager.NETWORK_PROVIDER) }.getOrNull()
        val bestLast = listOfNotNull(lastGps, lastNet).maxByOrNull { it.time }
        if (bestLast != null) {
            applyLocation(bestLast)
        }

        runCatching {
            if (lm.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
                lm.requestLocationUpdates(
                    LocationManager.GPS_PROVIDER,
                    1500L,
                    0f,
                    locationListener,
                    Looper.getMainLooper()
                )
            }
        }
        runCatching {
            if (lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
                lm.requestLocationUpdates(
                    LocationManager.NETWORK_PROVIDER,
                    3000L,
                    0f,
                    locationListener,
                    Looper.getMainLooper()
                )
            }
        }

        runCatching {
            lm.registerGnssStatusCallback(gnssStatusCallback, mainHandler)
        }
        runCatching {
            lm.addNmeaListener(nmeaListener, mainHandler)
        }
    }

    fun stop() {
        if (!isStarted) return
        val lm = locationManager ?: return
        isStarted = false
        runCatching { lm.removeUpdates(locationListener) }
        runCatching { lm.unregisterGnssStatusCallback(gnssStatusCallback) }
        runCatching { lm.removeNmeaListener(nmeaListener) }
    }

    fun clearNmea() {
        _state.update { it.copy(nmeaLogs = emptyList()) }
    }

    private fun applyLocation(loc: Location) {
        _state.update { current ->
            current.copy(
                coordinateType = "WGS-84",
                longitude = loc.longitude,
                latitude = loc.latitude,
                provider = loc.provider?.uppercase() ?: "GNSS",
                accuracyMeters = if (loc.hasAccuracy()) loc.accuracy else null,
                altitudeMeters = if (loc.hasAltitude()) loc.altitude else null,
                bearingDeg = if (loc.hasBearing()) loc.bearing else null,
                speedMps = if (loc.hasSpeed()) loc.speed else null,
                fixTimestampMs = loc.time,
                locationServiceEnabled = isLocationEnabled()
            )
        }
    }

    private fun isLocationEnabled(): Boolean {
        val lm = locationManager ?: return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            lm.isLocationEnabled
        } else {
            runCatching {
                lm.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
                    lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
            }.getOrDefault(false)
        }
    }

    private fun readGnssHardwareName(): String {
        val lm = locationManager ?: return "-"
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            runCatching { lm.gnssHardwareModelName }.getOrNull()?.takeIf { it.isNotBlank() }
                ?: "GNSS 芯片"
        } else {
            "GNSS 芯片"
        }
    }

    private fun mapConstellation(type: Int): GnssConstellation {
        return when (type) {
            GnssStatus.CONSTELLATION_GPS -> GnssConstellation.GPS
            GnssStatus.CONSTELLATION_GLONASS -> GnssConstellation.GLONASS
            GnssStatus.CONSTELLATION_QZSS -> GnssConstellation.QZSS
            GnssStatus.CONSTELLATION_BEIDOU -> GnssConstellation.BEIDOU
            GnssStatus.CONSTELLATION_GALILEO -> GnssConstellation.GALILEO
            GnssStatus.CONSTELLATION_SBAS -> GnssConstellation.SBAS
            else -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                    type == GnssStatus.CONSTELLATION_IRNSS
                ) {
                    GnssConstellation.IRNSS
                } else {
                    GnssConstellation.UNKNOWN
                }
            }
        }
    }
}
