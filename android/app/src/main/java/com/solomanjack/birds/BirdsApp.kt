package com.solomanjack.birds

import android.app.Application
import com.solomanjack.birds.audio.AudioPlayer
import com.solomanjack.birds.billing.BillingManager
import com.solomanjack.birds.data.BirdRepository
import com.solomanjack.birds.data.DataPackManager
import com.solomanjack.birds.data.EntitlementStore
import com.solomanjack.birds.data.OwnStickers

/** Holds the app-wide singletons (datapack, repository, audio engine). */
class BirdsApp : Application() {

    val dataPack: DataPackManager by lazy { DataPackManager(this) }
    /** Species whose sticker artwork is our own redraw (seed +
     *  background-refreshed manifest); gates every sticker display. */
    val ownStickers: OwnStickers by lazy { OwnStickers(this) }
    val history: com.solomanjack.birds.data.HistoryStore by lazy {
        com.solomanjack.birds.data.HistoryStore(this)
    }
    /** Life list （见过清单）: the user's own seen records, in a
     *  dedicated JSON file — never in the datapack DB. */
    val lifeList: com.solomanjack.birds.data.LifeListStore by lazy {
        com.solomanjack.birds.data.LifeListStore(this)
    }
    /** Paywall （付费墙第一期）: unlock state + Play Billing skeleton. */
    val entitlements: EntitlementStore by lazy { EntitlementStore(this) }
    val billing: BillingManager by lazy { BillingManager(this, entitlements) }
    val audioPlayer: AudioPlayer by lazy {
        AudioPlayer(this).also { player ->
            player.onPlayStarted = { np ->
                np.speciesId?.let { history.record(it) }
            }
        }
    }

    @Volatile
    private var repo: BirdRepository? = null

    /** Valid once the datapack phase is Ready. */
    fun repository(): BirdRepository =
        repo ?: BirdRepository(dataPack.database(), ownStickers).also { repo = it }
}
