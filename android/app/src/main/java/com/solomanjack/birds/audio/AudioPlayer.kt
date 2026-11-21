package com.solomanjack.birds.audio

import android.content.Context
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.exoplayer.ExoPlayer
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

/**
 * App-wide single audio engine — the same contract as the iOS AudioPlayer:
 * every surface subscribes to this one state, playback state lives on the
 * recording row itself (no bottom mini player bar, 泉 2026-11-19), and a
 * failed load surfaces `loadFailed` so the row can show its error state.
 * Lock-screen controls / queue playback are the same backlog as iOS.
 */
class AudioPlayer(context: Context) {

    data class NowPlaying(
        val url: String,
        val title: String,
        val subtitle: String,
        val sonoUrl: String? = null,
        val speciesId: String? = null,
    )

    private val player: ExoPlayer = ExoPlayer.Builder(context.applicationContext).build()
    private val scope = CoroutineScope(Dispatchers.Main)
    private var ticker: Job? = null

    private val _nowPlaying = MutableStateFlow<NowPlaying?>(null)
    val nowPlaying: StateFlow<NowPlaying?> = _nowPlaying

    private val _isPlaying = MutableStateFlow(false)
    val isPlaying: StateFlow<Boolean> = _isPlaying

    private val _loadFailed = MutableStateFlow(false)
    val loadFailed: StateFlow<Boolean> = _loadFailed

    // True while a newly started item is still connecting/buffering,
    // so rows can show a spinner instead of a misleading play glyph
    // （泉 2026-11-21: tapped-but-silent reads as a missed tap).
    private val _isLoading = MutableStateFlow(false)
    val isLoading: StateFlow<Boolean> = _isLoading

    private val _currentTime = MutableStateFlow(0.0)
    val currentTime: StateFlow<Double> = _currentTime

    private val _duration = MutableStateFlow(0.0)
    val duration: StateFlow<Double> = _duration

    init {
        player.addListener(object : Player.Listener {
            override fun onIsPlayingChanged(playing: Boolean) {
                _isPlaying.value = playing
            }

            override fun onPlaybackStateChanged(state: Int) {
                _isLoading.value = state == Player.STATE_BUFFERING
                if (state == Player.STATE_READY) {
                    val d = player.duration
                    if (d > 0) _duration.value = d / 1000.0
                } else if (state == Player.STATE_ENDED) {
                    _isPlaying.value = false
                    _currentTime.value = _duration.value
                }
            }

            override fun onPlayerError(error: PlaybackException) {
                _loadFailed.value = true
                _isPlaying.value = false
                _isLoading.value = false
            }
        })
    }

    fun play(item: NowPlaying) {
        onPlayStarted?.invoke(item)
        if (_nowPlaying.value?.url == item.url) {
            togglePlayPause()
            return
        }
        _loadFailed.value = false
        _isLoading.value = true
        _nowPlaying.value = item
        _currentTime.value = 0.0
        _duration.value = 0.0
        player.setMediaItem(MediaItem.fromUri(item.url))
        player.prepare()
        player.play()
        startTicker()
    }

    /** Fired on every play() so the app can record listening history. */
    var onPlayStarted: ((NowPlaying) -> Unit)? = null

    fun seekTo(seconds: Double) {
        player.seekTo((seconds * 1000).toLong())
        _currentTime.value = seconds
    }

    fun togglePlayPause() {
        if (player.isPlaying) {
            player.pause()
        } else {
            if (player.playbackState == Player.STATE_ENDED) player.seekTo(0)
            player.play()
            startTicker()
        }
    }

    /** Page-scoped playback （泉 2026-11-20): leaving the page that
     *  started a recording pauses it; state and position are kept. */
    fun pause() {
        if (player.isPlaying) player.pause()
    }

    fun stop() {
        player.stop()
        _nowPlaying.value = null
        _isPlaying.value = false
        _isLoading.value = false
        ticker?.cancel()
    }

    private fun startTicker() {
        ticker?.cancel()
        ticker = scope.launch {
            while (isActive) {
                _currentTime.value = player.currentPosition / 1000.0
                val d = player.duration
                if (d > 0) _duration.value = d / 1000.0
                delay(250)
            }
        }
    }
}
