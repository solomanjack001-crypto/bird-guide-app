package com.solomanjack.birds

import android.app.Application
import com.solomanjack.birds.audio.AudioPlayer
import com.solomanjack.birds.data.BirdRepository
import com.solomanjack.birds.data.DataPackManager

/** Holds the app-wide singletons (datapack, repository, audio engine). */
class BirdsApp : Application() {

    val dataPack: DataPackManager by lazy { DataPackManager(this) }
    val history: com.solomanjack.birds.data.HistoryStore by lazy {
        com.solomanjack.birds.data.HistoryStore(this)
    }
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
        repo ?: BirdRepository(dataPack.database()).also { repo = it }
}
