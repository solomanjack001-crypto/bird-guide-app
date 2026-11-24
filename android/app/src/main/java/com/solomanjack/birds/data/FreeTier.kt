package com.solomanjack.birds.data

import android.content.Context
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

/**
 * Free-tier species （免费层名单，泉 2026-11-22 定稿 34 种，
 * docs/free-tier-list-draft.md）：这些物种的照片与录音完整开放；
 * 其余物种在未解锁时只显示贴纸与基础资料（见 SpeciesDetailScreen
 * 的付费墙门控）。与 iOS 同口径，改名单时两端一起改。
 */
object FreeTier {
    val speciesIDs: Set<String> = setOf(
        "Passer_montanus",
        "Pica_serica",
        "Upupa_epops",
        "Hirundo_rustica",
        "Turdus_mandarinus",
        "Parus_cinereus",
        "Spilopelia_chinensis",
        "Pycnonotus_sinensis",
        "Pycnonotus_jocosus",
        "Garrulax_canorus",
        "Acridotheres_cristatellus",
        "Motacilla_alba",
        "Zosterops_simplex",
        "Cuculus_canorus",
        "Cyanopica_cyanus",
        "Spodiopsar_sericeus",
        "Alcedo_atthis",
        "Ardea_alba",
        "Ardea_cinerea",
        "Anas_platyrhynchos",
        "Urocissa_erythroryncha",
        "Phoenicurus_auroreus",
        "Saxicola_maurus",
        "Lonchura_striata",
        "Falco_tinnunculus",
        "Milvus_migrans",
        "Phylloscopus_inornatus",
        "Lonchura_punctulata",
        "Chloris_sinica",
        "Leiothrix_lutea",
        "Egretta_garzetta",
        "Aegithalos_glaucogularis",
        "Fulica_atra",
        "Elanus_caeruleus",
    )

    fun isFree(id: String): Boolean = id in speciesIDs
}

/**
 * 完整版解锁状态（付费墙第一期，2026-11-22）：本地持久化，
 * 不做账号体系（泉 2026-11-22 拍板 v1 不做用户管理，靠 IAP
 * 恢复购买找回）。Billing 购买成功 / 恢复购买命中时由
 * BillingManager 调 setUnlocked() 写入。
 *
 * 对外读到的 [unlocked] = Billing 真值 OR DEBUG 覆盖位：
 * setUnlocked() 只写 Billing 一侧，所以调试开关不会被购买
 * 回调冲掉、也不会污染真实购买状态。与 iOS 同构。
 */
class EntitlementStore(context: Context) {
    private val prefs =
        context.getSharedPreferences(PREFS_FILE, Context.MODE_PRIVATE)

    /** Billing truth only; persisted under [KEY_UNLOCKED]. */
    private var billingTruth: Boolean = prefs.getBoolean(KEY_UNLOCKED, false)

    private val _debugUnlocked =
        MutableStateFlow(prefs.getBoolean(KEY_DEBUG_UNLOCKED, false))

    /** DEBUG-only manual override, persisted separately. */
    val debugUnlocked: StateFlow<Boolean> = _debugUnlocked.asStateFlow()

    private val _unlocked =
        MutableStateFlow(billingTruth || _debugUnlocked.value)
    val unlocked: StateFlow<Boolean> = _unlocked.asStateFlow()

    fun isUnlocked(): Boolean = _unlocked.value

    private fun recompute() {
        _unlocked.value = billingTruth || _debugUnlocked.value
    }

    /** Billing purchase / restore path: records the billing side only. */
    fun setUnlocked(value: Boolean = true) {
        billingTruth = value
        prefs.edit().putBoolean(KEY_UNLOCKED, value).apply()
        recompute()
    }

    /**
     * DEBUG override: persists the flag and re-evaluates
     * [unlocked] immediately (no relaunch). Only reachable from
     * the BuildConfig.DEBUG-gated Profile row.
     */
    fun setDebugUnlocked(value: Boolean) {
        prefs.edit().putBoolean(KEY_DEBUG_UNLOCKED, value).apply()
        _debugUnlocked.value = value
        recompute()
    }

    private companion object {
        const val PREFS_FILE = "alcedo"
        const val KEY_UNLOCKED = "full_unlocked"
        const val KEY_DEBUG_UNLOCKED = "debug_unlocked"
    }
}
