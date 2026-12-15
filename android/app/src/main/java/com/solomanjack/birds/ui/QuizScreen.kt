package com.solomanjack.birds.ui

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.keyframes
import androidx.compose.animation.core.spring
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Pause
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.solomanjack.birds.BirdsApp
import com.solomanjack.birds.R
import com.solomanjack.birds.audio.AudioPlayer
import com.solomanjack.birds.data.BirdsApi
import com.solomanjack.birds.data.Quiz
import com.solomanjack.birds.data.QuizQuestion
import com.solomanjack.birds.data.SpeciesSummary
import com.solomanjack.birds.theme.BirdsColors
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Guess-the-call quiz (iOS QuizView parity): 5 questions from
 *  /v1/quiz, options resolved against the local pack's names. */
@Composable
fun QuizScreen(app: BirdsApp, onOpenSpecies: (String) -> Unit) {
    // Page-scoped playback （泉 2026-11-20).
    DisposableEffect(Unit) {
        onDispose { app.audioPlayer.pause() }
    }
    val dark = isSystemInDarkTheme()
    val scope = rememberCoroutineScope()
    var quiz by remember { mutableStateOf<Quiz?>(null) }
    var loadError by remember { mutableStateOf(false) }
    var index by remember { mutableIntStateOf(0) }
    var picked by remember { mutableStateOf<String?>(null) }
    var score by remember { mutableIntStateOf(0) }
    var finished by remember { mutableStateOf(false) }
    var summaries by remember { mutableStateOf<Map<String, SpeciesSummary>>(emptyMap()) }

    fun load() {
        scope.launch {
            loadError = false
            quiz = null
            try {
                val q = BirdsApi.quiz(5)
                val map = withContext(Dispatchers.IO) {
                    val repo = app.repository()
                    q.questions.flatMap { it.options }.map { it.speciesId }
                        .plus(q.questions.map { it.answerSpeciesId })
                        .distinct().mapNotNull { id -> repo.speciesById(id)?.let { id to it } }
                        .toMap()
                }
                summaries = map
                quiz = q
                index = 0
                picked = null
                score = 0
                finished = false
            } catch (e: Exception) {
                loadError = true
            }
        }
    }
    LaunchedEffect(Unit) { load() }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 24.dp),
    ) {
        Spacer(Modifier.height(18.dp))
        Text(
            stringResource(R.string.tab_quiz),
            fontSize = 28.sp, fontWeight = FontWeight.ExtraBold,
            color = BirdsColors.ink(dark),
        )
        Spacer(Modifier.height(14.dp))

        val q = quiz
        when {
            loadError -> {
                GlassCard(Modifier.fillMaxWidth(), radius = 20) {
                    Column(Modifier.padding(20.dp)) {
                        Text(stringResource(R.string.quiz_load_error),
                            fontWeight = FontWeight.Bold, color = BirdsColors.ink(dark))
                        Spacer(Modifier.height(10.dp))
                        Button(onClick = { load() }) { Text(stringResource(R.string.retry)) }
                    }
                }
            }
            q == null -> {
                Box(Modifier.fillMaxWidth().padding(top = 40.dp), contentAlignment = Alignment.Center) {
                    CircularProgressIndicator(color = BirdsColors.moss(dark))
                }
            }
            finished -> {
                QuizResult(q.questions.size, score, dark) { load() }
            }
            else -> {
                val question = q.questions[index]
                Text(
                    stringResource(R.string.quiz_progress, index + 1, q.questions.size),
                    fontSize = 12.sp, fontWeight = FontWeight.SemiBold,
                    color = BirdsColors.mossDeep(dark),
                )
                Text(
                    stringResource(R.string.quiz_score_streak, score),
                    fontSize = 12.sp, color = BirdsColors.inkSub(dark),
                    modifier = Modifier.padding(top = 2.dp),
                )
                Spacer(Modifier.height(12.dp))
                QuizQuestionCard(app, question, dark)
                Spacer(Modifier.height(14.dp))
                question.options.forEach { opt ->
                    val summary = summaries[opt.speciesId]
                    val isAnswer = opt.speciesId == question.answerSpeciesId
                    val isPicked = picked == opt.speciesId
                    QuizOptionRow(
                        name = summary?.displayName ?: opt.nameZh ?: opt.nameEn,
                        scientific = summary?.scientificName ?: opt.nameEn,
                        imageUrl = summary?.displayImageUrl,
                        state = when {
                            picked == null -> 0
                            isAnswer -> 1
                            isPicked -> 2
                            else -> 0
                        },
                        dark = dark,
                    ) {
                        if (picked == null) {
                            picked = opt.speciesId
                            if (isAnswer) score += 1
                        }
                    }
                    Spacer(Modifier.height(8.dp))
                }
                if (picked != null) {
                    Spacer(Modifier.height(6.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        Button(
                            onClick = {
                                if (index + 1 < q.questions.size) {
                                    index += 1
                                    picked = null
                                } else {
                                    finished = true
                                }
                            },
                            colors = ButtonDefaults.buttonColors(
                                containerColor = BirdsColors.mossDeep(dark)),
                        ) {
                            Text(stringResource(
                                if (index + 1 < q.questions.size) R.string.quiz_next
                                else R.string.quiz_show_result))
                        }
                        Button(
                            onClick = { onOpenSpecies(question.answerSpeciesId) },
                            colors = ButtonDefaults.buttonColors(
                                containerColor = BirdsColors.mossTint(dark),
                                contentColor = BirdsColors.mossDeep(dark)),
                        ) { Text(stringResource(R.string.quiz_view_species)) }
                    }
                }
            }
        }
        Spacer(Modifier.height(24.dp))
    }
}

@Composable
private fun QuizQuestionCard(app: BirdsApp, question: QuizQuestion, dark: Boolean) {
    val player = app.audioPlayer
    val nowPlaying by player.nowPlaying.collectAsState()
    val isPlaying by player.isPlaying.collectAsState()
    val active = nowPlaying?.url == question.audioUrl
    GlassCard(Modifier.fillMaxWidth(), radius = 24) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(20.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Text(
                stringResource(R.string.quiz_prompt),
                fontSize = 17.sp, fontWeight = FontWeight.Bold,
                color = BirdsColors.ink(dark),
            )
            Text(
                stringResource(
                    R.string.quiz_recordist,
                    question.recordist ?: stringResource(R.string.quiz_unknown),
                ) + (question.license?.let { " · $it" } ?: ""),
                fontSize = 11.sp, color = BirdsColors.inkSub(dark),
                modifier = Modifier.padding(top = 6.dp),
            )
            Spacer(Modifier.height(16.dp))
            Box(
                modifier = Modifier
                    .size(72.dp)
                    .shadow(10.dp, CircleShape)
                    .background(BirdsColors.mossDeep(dark), CircleShape)
                    .clip(CircleShape)
                    .clickable {
                        if (active) player.togglePlayPause()
                        else player.play(
                            AudioPlayer.NowPlaying(
                                url = question.audioUrl,
                                title = "",
                                subtitle = question.callType ?: "",
                            )
                        )
                    },
                contentAlignment = Alignment.Center,
            ) {
                Icon(
                    if (active && isPlaying) Icons.Filled.Pause else Icons.Filled.PlayArrow,
                    contentDescription = null,
                    tint = androidx.compose.ui.graphics.Color.White,
                    modifier = Modifier.size(34.dp),
                )
            }
        }
    }
}

@Composable
private fun QuizOptionRow(
    name: String,
    scientific: String,
    imageUrl: String?,
    state: Int, // 0 idle, 1 correct, 2 wrong pick
    dark: Boolean,
    onClick: () -> Unit,
) {
    val shape = RoundedCornerShape(16.dp)
    val bg = when (state) {
        1 -> BirdsColors.mossTint(dark).copy(alpha = 0.8f)
        2 -> BirdsColors.Danger.copy(alpha = 0.12f)
        else -> BirdsColors.glassFill(dark)
    }
    // Answer feedback micro-interactions (晨雾青谷 palette):
    // correct = 青碧 -> 琥珀 gradient border + soft moss glow +
    // spring pop; wrong pick = one gentle shake. All transform /
    // shadow only — row size and logic are untouched.
    val correctPop = rememberSpringPopScale(state == 1, peak = 1.03f, popOnTrueOnly = true)
    val glow by animateFloatAsState(
        targetValue = if (state == 1) 12f else 0f,
        animationSpec = spring(
            dampingRatio = Spring.DampingRatioMediumBouncy,
            stiffness = Spring.StiffnessMediumLow,
        ),
        label = "quiz-glow",
    )
    val shakeX = remember { Animatable(0f) }
    LaunchedEffect(state) {
        if (state == 2) {
            shakeX.animateTo(
                targetValue = 0f,
                animationSpec = keyframes {
                    durationMillis = 280
                    0f at 0
                    -6f at 60
                    6f at 130
                    -4f at 200
                    0f at 280
                },
            )
        }
    }
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .graphicsLayer {
                scaleX = correctPop
                scaleY = correctPop
                translationX = shakeX.value
            }
            .shadow(
                // coerce: the bouncy spring can overshoot below 0
                // on the way back down; shadow elevation must not.
                elevation = glow.coerceAtLeast(0f).dp, shape = shape,
                ambientColor = BirdsColors.moss(dark).copy(alpha = 0.45f),
                spotColor = BirdsColors.ochre(dark).copy(alpha = 0.45f),
            )
            .background(bg, shape)
            .then(
                when (state) {
                    1 -> Modifier.border(
                        1.5.dp,
                        Brush.linearGradient(
                            listOf(BirdsColors.moss(dark), BirdsColors.ochre(dark))
                        ),
                        shape,
                    )
                    2 -> Modifier.border(1.5.dp, BirdsColors.Danger, shape)
                    else -> Modifier.border(1.5.dp, BirdsColors.glassBorder(dark), shape)
                }
            )
            .clip(shape)
            .clickable { onClick() }
            .padding(horizontal = 12.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (imageUrl != null) {
            StickerView(imageUrl, 40)
            Spacer(Modifier.size(10.dp))
        }
        Column(Modifier.weight(1f)) {
            Text(name, fontSize = 14.sp, fontWeight = FontWeight.Bold,
                color = BirdsColors.ink(dark), maxLines = 1)
            Text(scientific, fontSize = 10.5.sp, fontStyle = FontStyle.Italic,
                color = BirdsColors.inkSub(dark), maxLines = 1)
        }
        if (state == 1) {
            Icon(Icons.Filled.Check, contentDescription = null,
                tint = BirdsColors.mossDeep(dark), modifier = Modifier.size(20.dp))
        } else if (state == 2) {
            Icon(Icons.Filled.Close, contentDescription = null,
                tint = BirdsColors.Danger, modifier = Modifier.size(20.dp))
        }
    }
}

@Composable
private fun QuizResult(total: Int, score: Int, dark: Boolean, onAgain: () -> Unit) {
    GlassCard(Modifier.fillMaxWidth(), radius = 24) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(24.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Text(stringResource(R.string.quiz_result_title),
                fontSize = 13.sp, fontWeight = FontWeight.SemiBold,
                color = BirdsColors.inkSub(dark))
            Text(
                "$score / $total",
                fontSize = 44.sp, fontWeight = FontWeight.ExtraBold,
                color = BirdsColors.ink(dark),
                modifier = Modifier.padding(top = 8.dp),
            )
            Text(
                stringResource(
                    if (score == total) R.string.quiz_perfect else R.string.quiz_encourage),
                fontSize = 14.sp, color = BirdsColors.inkSub(dark),
                modifier = Modifier.padding(top = 6.dp),
            )
            Spacer(Modifier.height(16.dp))
            Button(
                onClick = onAgain,
                colors = ButtonDefaults.buttonColors(
                    containerColor = BirdsColors.mossDeep(dark)),
            ) { Text(stringResource(R.string.quiz_again)) }
        }
    }
}
