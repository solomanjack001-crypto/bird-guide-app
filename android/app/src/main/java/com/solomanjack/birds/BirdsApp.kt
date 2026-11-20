package com.solomanjack.birds

import android.app.Application
import com.solomanjack.birds.audio.AudioPlayer
import com.solomanjack.birds.data.BirdRepository
import com.solomanjack.birds.data.DataPackManager

/** Holds the app-wide singletons (datapack, repository, audio engine). */
class BirdsApp : Application() {

    val dataPack: DataPackManager by lazy { DataPackManager(this) }
    val audioPlayer: AudioPlayer by lazy { AudioPlayer(this) }

    @Volatile
    private var repo: BirdRepository? = null

    /** Valid once the datapack phase is Ready. */
    fun repository(): BirdRepository =
        repo ?: BirdRepository(dataPack.database()).also { repo = it }
}
