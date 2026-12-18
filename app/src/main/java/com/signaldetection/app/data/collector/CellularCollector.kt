package com.signaldetection.app.data.collector

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.telephony.CellIdentityGsm
import android.telephony.CellIdentityLte
import android.telephony.CellIdentityNr
import android.telephony.CellIdentityWcdma
import android.telephony.CellInfo
import android.telephony.CellInfoGsm
import android.telephony.CellInfoLte
import android.telephony.CellInfoNr
import android.telephony.CellInfoWcdma
import android.telephony.CellSignalStrengthGsm
import android.telephony.CellSignalStrengthLte
import android.telephony.CellSignalStrengthNr
import android.telephony.CellSignalStrengthWcdma
import android.telephony.SubscriptionManager
import android.telephony.TelephonyManager
import androidx.core.content.ContextCompat
import com.signaldetection.app.data.model.NeighborCellInfo
import com.signaldetection.app.data.model.ServingCellInfo
import com.signaldetection.app.data.model.SimSlotState
import com.signaldetection.app.data.util.SignalConverters

/**
 * Collects real dual-SIM cellular telemetry purely offline via Android TelephonyManager & SubscriptionManager.
 */
class CellularCollector(private val context: Context) {

    private val telephonyManager =
        context.getSystemService(Context.TELEPHONY_SERVICE) as? TelephonyManager
    private val subscriptionManager =
        context.getSystemService(Context.TELEPHONY_SUBSCRIPTION_SERVICE) as? SubscriptionManager

    fun hasRequiredPermissions(): Pair<Boolean, Boolean> {
        val location = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.ACCESS_FINE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
        val phone = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.READ_PHONE_STATE
        ) == PackageManager.PERMISSION_GRANTED
        return location to phone
    }

    @SuppressLint("MissingPermission")
    fun collectSlots(existingSlots: List<SimSlotState>): List<SimSlotState> {
        val tm = telephonyManager ?: return existingSlots
        val (hasLocation, hasPhone) = hasRequiredPermissions()
        val defaultDataSubId = SubscriptionManager.getDefaultDataSubscriptionId()

        val activeSubs = if (hasPhone) {
            runCatching { subscriptionManager?.activeSubscriptionInfoList.orEmpty() }
                .getOrDefault(emptyList())
        } else {
            emptyList()
        }

        // Collect raw allCellInfo once as fallback if per-sub API returns shared list
        val sharedCells = if (hasLocation) {
            runCatching { tm.allCellInfo.orEmpty() }.getOrDefault(emptyList())
        } else {
            emptyList()
        }

        val slotMap = activeSubs.associateBy { it.simSlotIndex }
        val slots = (0..1).map { slotIndex ->
            val previous = existingSlots.getOrNull(slotIndex) ?: SimSlotState(slotIndex)
            val subInfo = slotMap[slotIndex]

            if (subInfo != null) {
                val subId = subInfo.subscriptionId
                val slotTm = runCatching { tm.createForSubscriptionId(subId) }.getOrDefault(tm)
                val mcc = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    subInfo.mccString ?: "-"
                } else {
                    @Suppress("DEPRECATION")
                    subInfo.mcc.takeIf { it > 0 }?.toString() ?: "-"
                }
                val mnc = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    subInfo.mncString ?: "-"
                } else {
                    @Suppress("DEPRECATION")
                    subInfo.mnc.takeIf { it >= 0 }?.toString()?.padStart(2, '0') ?: "-"
                }

                val carrierName = subInfo.carrierName?.toString()?.takeIf { it.isNotBlank() }
                    ?: slotTm.networkOperatorName?.takeIf { it.isNotBlank() }
                    ?: "运营商 ${slotIndex + 1}"

                val slotCells = if (hasLocation) {
                    runCatching { slotTm.allCellInfo.orEmpty() }.getOrDefault(emptyList())
                        .ifEmpty { if (slotIndex == 0) sharedCells else emptyList() }
                } else {
                    emptyList()
                }

                val (serving, neighbors) = parseCells(
                    slotTm = slotTm,
                    cells = slotCells,
                    hasPhone = hasPhone,
                    expectedMcc = mcc,
                    expectedMnc = mnc
                )

                previous.copy(
                    subscriptionId = subId,
                    hasSim = true,
                    carrierName = carrierName,
                    simDisplayName = subInfo.displayName?.toString()?.takeIf { it.isNotBlank() }
                        ?: "卡槽 ${slotIndex + 1}",
                    mcc = mcc,
                    mnc = mnc,
                    countryIso = subInfo.countryIso?.uppercase() ?: "-",
                    isRoaming = runCatching { slotTm.isNetworkRoaming }.getOrDefault(false),
                    isDefaultData = subId == defaultDataSubId,
                    servingCell = serving,
                    neighborCells = neighbors
                )
            } else if (slotIndex == 0 && !hasPhone) {
                // Fallback for slot 0 before READ_PHONE_STATE is granted
                val op = runCatching { tm.networkOperator }.getOrDefault("")
                val opName = runCatching { tm.networkOperatorName }.getOrDefault("")
                val hasSimState = runCatching { tm.simState == TelephonyManager.SIM_STATE_READY }.getOrDefault(false)
                val mcc = if (op.length >= 3) op.substring(0, 3) else "-"
                val mnc = if (op.length >= 5) op.substring(3) else "-"
                val (serving, neighbors) = parseCells(tm, sharedCells, false, mcc, mnc)
                previous.copy(
                    hasSim = hasSimState || opName.isNotBlank() || sharedCells.isNotEmpty(),
                    carrierName = opName.ifBlank { if (hasSimState) "已插卡（需授予电话权限）" else "未插卡" },
                    mcc = mcc,
                    mnc = mnc,
                    servingCell = serving,
                    neighborCells = neighbors
                )
            } else {
                previous.copy(
                    subscriptionId = -1,
                    hasSim = false,
                    carrierName = "未插卡",
                    mcc = "-",
                    mnc = "-",
                    isRoaming = false,
                    isDefaultData = false,
                    servingCell = ServingCellInfo(),
                    neighborCells = emptyList()
                )
            }
        }
        return slots
    }

    @SuppressLint("MissingPermission")
    private fun parseCells(
        slotTm: TelephonyManager,
        cells: List<CellInfo>,
        hasPhone: Boolean,
        expectedMcc: String,
        expectedMnc: String
    ): Pair<ServingCellInfo, List<NeighborCellInfo>> {
        val dataNetType = if (hasPhone) {
            runCatching { networkTypeToString(slotTm.dataNetworkType) }.getOrDefault("-")
        } else {
            "-"
        }

        // Filter registered cells matching this slot's PLMN if possible
        val registeredCells = cells.filter { it.isRegistered }
        val matchedRegistered = registeredCells.firstOrNull { cell ->
            val (cMcc, cMnc) = extractPlmn(cell)
            expectedMcc != "-" && cMcc == expectedMcc && cMnc == expectedMnc
        } ?: registeredCells.firstOrNull()

        var serving = if (matchedRegistered != null) {
            parseServingCell(matchedRegistered, dataNetType)
        } else {
            ServingCellInfo(dataNetworkType = dataNetType)
        }

        // Fallback to TelephonyManager.signalStrength if serving cell lacks RSRP/RSRQ/SINR (common on newer Huawei/OEM ROMs)
        if (serving.rsrp == null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val strength = runCatching { slotTm.signalStrength }.getOrNull()
            if (strength != null) {
                val nr = strength.getCellSignalStrengths(CellSignalStrengthNr::class.java).firstOrNull()
                val lte = strength.getCellSignalStrengths(CellSignalStrengthLte::class.java).firstOrNull()
                val wcdma = strength.getCellSignalStrengths(CellSignalStrengthWcdma::class.java).firstOrNull()
                val gsm = strength.getCellSignalStrengths(CellSignalStrengthGsm::class.java).firstOrNull()

                serving = when {
                    nr != null -> serving.copy(
                        cellType = if (serving.cellType == "-") "5G NR" else serving.cellType,
                        rsrp = validInt(nr.ssRsrp),
                        rsrq = validInt(nr.ssRsrq),
                        sinr = validInt(nr.ssSinr)?.toFloat(),
                        apiRestrictedHint = matchedRegistered == null
                    )
                    lte != null -> serving.copy(
                        cellType = if (serving.cellType == "-") "LTE" else serving.cellType,
                        rssi = validInt(lte.rssi),
                        rsrp = validInt(lte.rsrp),
                        rsrq = validInt(lte.rsrq),
                        sinr = validLteSinr(lte.rssnr),
                        apiRestrictedHint = matchedRegistered == null
                    )
                    wcdma != null -> serving.copy(
                        cellType = if (serving.cellType == "-") "WCDMA" else serving.cellType,
                        rsrp = validInt(wcdma.dbm),
                        apiRestrictedHint = matchedRegistered == null
                    )
                    gsm != null -> serving.copy(
                        cellType = if (serving.cellType == "-") "GSM" else serving.cellType,
                        rsrp = validInt(gsm.dbm),
                        apiRestrictedHint = matchedRegistered == null
                    )
                    else -> serving.copy(apiRestrictedHint = matchedRegistered == null)
                }
            }
        } else if (serving.band == "-" && serving.pci == null && serving.arfcn == null && serving.rsrp != null) {
            serving = serving.copy(apiRestrictedHint = true)
        }

        val neighbors = cells
            .filter { it !== matchedRegistered }
            .mapNotNull { parseNeighborCell(it) }
            .sortedByDescending { it.rsrp ?: Int.MIN_VALUE }

        return serving to neighbors
    }

    private fun parseServingCell(cell: CellInfo, dataNetType: String): ServingCellInfo {
        return when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && cell is CellInfoNr -> {
                val id = cell.cellIdentity as? CellIdentityNr
                val sig = cell.cellSignalStrength as? CellSignalStrengthNr
                val nrarfcn = validInt(id?.nrarfcn)
                val band = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && id != null && id.bands.isNotEmpty()) {
                    "N${id.bands.first()}"
                } else {
                    SignalConverters.nrArfcnToBand(nrarfcn)
                }
                val nci = id?.nci?.takeIf { it != Long.MAX_VALUE && it >= 0 }
                ServingCellInfo(
                    dataNetworkType = dataNetType.ifBlank { "NR" },
                    cellType = "5G NR",
                    band = band,
                    arfcn = nrarfcn,
                    pci = validInt(id?.pci),
                    tac = validInt(id?.tac),
                    ci = nci,
                    enbId = nci?.let { it shr 14 },
                    rsrp = validInt(sig?.ssRsrp) ?: validInt(sig?.csiRsrp),
                    rsrq = validInt(sig?.ssRsrq) ?: validInt(sig?.csiRsrq),
                    sinr = validInt(sig?.ssSinr)?.toFloat() ?: validInt(sig?.csiSinr)?.toFloat()
                )
            }

            cell is CellInfoLte -> {
                val id = cell.cellIdentity
                val sig = cell.cellSignalStrength
                val earfcn = validInt(id.earfcn)
                val band = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && id.bands.isNotEmpty()) {
                    "B${id.bands.first()}"
                } else {
                    SignalConverters.lteEarfcnToBand(earfcn)
                }
                val ci = validInt(id.ci)?.toLong()
                val bw = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) validInt(id.bandwidth) else null
                val rssi = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) validInt(sig.rssi) else null
                ServingCellInfo(
                    dataNetworkType = dataNetType.ifBlank { "LTE" },
                    cellType = "LTE",
                    band = band,
                    arfcn = earfcn,
                    pci = validInt(id.pci),
                    tac = validInt(id.tac),
                    ci = ci,
                    enbId = ci?.let { it shr 8 },
                    bandwidthKhz = bw,
                    rssi = rssi,
                    rsrp = validInt(sig.rsrp),
                    rsrq = validInt(sig.rsrq),
                    sinr = validLteSinr(sig.rssnr),
                    timingAdvance = validInt(sig.timingAdvance)
                )
            }

            cell is CellInfoWcdma -> {
                val id = cell.cellIdentity
                val sig = cell.cellSignalStrength
                ServingCellInfo(
                    dataNetworkType = dataNetType.ifBlank { "WCDMA" },
                    cellType = "WCDMA",
                    band = "3G",
                    arfcn = validInt(id.uarfcn),
                    pci = validInt(id.psc),
                    tac = validInt(id.lac),
                    ci = validInt(id.cid)?.toLong(),
                    rsrp = validInt(sig.dbm)
                )
            }

            cell is CellInfoGsm -> {
                val id = cell.cellIdentity
                val sig = cell.cellSignalStrength
                ServingCellInfo(
                    dataNetworkType = dataNetType.ifBlank { "GSM" },
                    cellType = "GSM",
                    band = "2G",
                    arfcn = validInt(id.arfcn),
                    pci = validInt(id.bsic),
                    tac = validInt(id.lac),
                    ci = validInt(id.cid)?.toLong(),
                    rssi = validInt(sig.dbm),
                    rsrp = validInt(sig.dbm)
                )
            }

            else -> ServingCellInfo(dataNetworkType = dataNetType)
        }
    }

    private fun parseNeighborCell(cell: CellInfo): NeighborCellInfo? {
        return when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && cell is CellInfoNr -> {
                val id = cell.cellIdentity as? CellIdentityNr
                val sig = cell.cellSignalStrength as? CellSignalStrengthNr
                val nrarfcn = validInt(id?.nrarfcn)
                val band = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && id != null && id.bands.isNotEmpty()) {
                    "N${id.bands.first()}"
                } else {
                    SignalConverters.nrArfcnToBand(nrarfcn)
                }
                NeighborCellInfo(
                    cellType = "NR",
                    band = band,
                    arfcn = nrarfcn,
                    pci = validInt(id?.pci),
                    rssi = null,
                    rsrp = validInt(sig?.ssRsrp) ?: validInt(sig?.csiRsrp),
                    rsrq = validInt(sig?.ssRsrq) ?: validInt(sig?.csiRsrq)
                )
            }

            cell is CellInfoLte -> {
                val id = cell.cellIdentity
                val sig = cell.cellSignalStrength
                val earfcn = validInt(id.earfcn)
                val band = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && id.bands.isNotEmpty()) {
                    "B${id.bands.first()}"
                } else {
                    SignalConverters.lteEarfcnToBand(earfcn)
                }
                NeighborCellInfo(
                    cellType = "LTE",
                    band = band,
                    arfcn = earfcn,
                    pci = validInt(id.pci),
                    rssi = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) validInt(sig.rssi) else null,
                    rsrp = validInt(sig.rsrp),
                    rsrq = validInt(sig.rsrq)
                )
            }

            cell is CellInfoWcdma -> {
                val id = cell.cellIdentity
                val sig = cell.cellSignalStrength
                NeighborCellInfo(
                    cellType = "3G",
                    band = "WCDMA",
                    arfcn = validInt(id.uarfcn),
                    pci = validInt(id.psc),
                    rssi = validInt(sig.dbm),
                    rsrp = validInt(sig.dbm),
                    rsrq = null
                )
            }

            cell is CellInfoGsm -> {
                val id = cell.cellIdentity
                val sig = cell.cellSignalStrength
                NeighborCellInfo(
                    cellType = "2G",
                    band = "GSM",
                    arfcn = validInt(id.arfcn),
                    pci = validInt(id.bsic),
                    rssi = validInt(sig.dbm),
                    rsrp = validInt(sig.dbm),
                    rsrq = null
                )
            }

            else -> null
        }
    }

    private fun extractPlmn(cell: CellInfo): Pair<String?, String?> {
        return when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && cell is CellInfoNr -> {
                val id = cell.cellIdentity as? CellIdentityNr
                id?.mccString to id?.mncString
            }
            cell is CellInfoLte -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    cell.cellIdentity.mccString to cell.cellIdentity.mncString
                } else {
                    @Suppress("DEPRECATION")
                    cell.cellIdentity.mcc.toString() to cell.cellIdentity.mnc.toString().padStart(2, '0')
                }
            }
            cell is CellInfoWcdma -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    cell.cellIdentity.mccString to cell.cellIdentity.mncString
                } else {
                    null to null
                }
            }
            cell is CellInfoGsm -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    cell.cellIdentity.mccString to cell.cellIdentity.mncString
                } else {
                    null to null
                }
            }
            else -> null to null
        }
    }

    private fun validInt(value: Int?): Int? {
        if (value == null || value == Int.MAX_VALUE || value == Int.MIN_VALUE || value == CellInfo.UNAVAILABLE) {
            return null
        }
        return value
    }

    private fun validLteSinr(rssnr: Int): Float? {
        if (rssnr == Int.MAX_VALUE || rssnr == CellInfo.UNAVAILABLE || rssnr < -200 || rssnr > 300) {
            return null
        }
        // Android reports LTE RSSNR in dB (typically -20..30); some modems report in 0.1 dB units (>35)
        return if (rssnr > 35 || rssnr < -25) rssnr / 10f else rssnr.toFloat()
    }

    private fun networkTypeToString(type: Int): String {
        return when (type) {
            TelephonyManager.NETWORK_TYPE_NR -> "5G NR"
            TelephonyManager.NETWORK_TYPE_LTE -> "LTE"
            TelephonyManager.NETWORK_TYPE_HSPAP -> "HSPA+"
            TelephonyManager.NETWORK_TYPE_HSPA -> "HSPA"
            TelephonyManager.NETWORK_TYPE_HSDPA -> "HSDPA"
            TelephonyManager.NETWORK_TYPE_HSUPA -> "HSUPA"
            TelephonyManager.NETWORK_TYPE_UMTS -> "WCDMA"
            TelephonyManager.NETWORK_TYPE_TD_SCDMA -> "TD-SCDMA"
            TelephonyManager.NETWORK_TYPE_EVDO_0,
            TelephonyManager.NETWORK_TYPE_EVDO_A,
            TelephonyManager.NETWORK_TYPE_EVDO_B -> "EVDO"
            TelephonyManager.NETWORK_TYPE_CDMA,
            TelephonyManager.NETWORK_TYPE_1xRTT -> "CDMA"
            TelephonyManager.NETWORK_TYPE_EDGE -> "EDGE"
            TelephonyManager.NETWORK_TYPE_GPRS -> "GPRS"
            TelephonyManager.NETWORK_TYPE_GSM -> "GSM"
            TelephonyManager.NETWORK_TYPE_IWLAN -> "IWLAN"
            else -> "未知"
        }
    }
}
