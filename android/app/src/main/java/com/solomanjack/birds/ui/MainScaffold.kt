package com.solomanjack.birds.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Explore
import androidx.compose.material.icons.filled.Hearing
import androidx.compose.material.icons.filled.MenuBook
import androidx.compose.material.icons.filled.Person
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.navigation.NavGraph.Companion.findStartDestination
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.navigation.compose.rememberNavController
import com.solomanjack.birds.BirdsApp
import com.solomanjack.birds.R
import com.solomanjack.birds.data.DataPackManager
import com.solomanjack.birds.theme.BirdsColors
import kotlinx.coroutines.launch

/** Root: gate on the datapack, then show the tab scaffold. */
@Composable
fun RootScreen() {
    val context = LocalContext.current
    val app = remember { context.applicationContext as BirdsApp }
    val phase by app.dataPack.phase.collectAsState()
    val scope = rememberCoroutineScope()

    LaunchedEffect(Unit) { app.dataPack.ensure() }

    if (phase == DataPackManager.Phase.Ready) {
        // First launch: deep-sky welcome cover once (spec 2026-11-20).
        val prefs = remember { context.getSharedPreferences("birds_ui", android.content.Context.MODE_PRIVATE) }
        var welcomeSeen by remember { mutableStateOf(prefs.getBoolean("welcome_seen", false)) }
        if (!welcomeSeen) {
            WelcomeScreen {
                prefs.edit().putBoolean("welcome_seen", true).apply()
                welcomeSeen = true
            }
        } else {
            MainScaffold(app)
        }
    } else {
        PackGateScreen(phase) { scope.launch { app.dataPack.ensure() } }
    }
}

@Composable
private fun PackGateScreen(phase: DataPackManager.Phase, onRetry: () -> Unit) {
    val dark = androidx.compose.foundation.isSystemInDarkTheme()
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(BirdsColors.pageBrush(dark)),
        contentAlignment = Alignment.Center,
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            when (phase) {
                is DataPackManager.Phase.Downloading -> {
                    Text(stringResource(R.string.pack_downloading), color = BirdsColors.inkSub(dark))
                    Spacer(Modifier.height(16.dp))
                    LinearProgressIndicator(
                        progress = { phase.fraction },
                        modifier = Modifier.padding(horizontal = 48.dp),
                        color = BirdsColors.moss(dark),
                    )
                }
                is DataPackManager.Phase.Failed -> {
                    Text(
                        stringResource(R.string.pack_failed, phase.message),
                        color = BirdsColors.Danger,
                        modifier = Modifier.padding(horizontal = 32.dp),
                    )
                    Spacer(Modifier.height(16.dp))
                    Button(onClick = onRetry) { Text(stringResource(R.string.retry)) }
                }
                else -> {
                    CircularProgressIndicator(color = BirdsColors.moss(dark))
                    Spacer(Modifier.height(16.dp))
                    Text(stringResource(R.string.pack_preparing), color = BirdsColors.inkSub(dark))
                }
            }
        }
    }
}

private data class Tab(val route: String, val labelRes: Int, val icon: ImageVector)

private val Tabs = listOf(
    Tab("discover", R.string.tab_discover, Icons.Filled.Explore),
    Tab("guide", R.string.tab_guide, Icons.Filled.MenuBook),
    Tab("quiz", R.string.tab_quiz, Icons.Filled.Hearing),
    Tab("profile", R.string.tab_profile, Icons.Filled.Person),
)

@Composable
fun MainScaffold(app: BirdsApp) {
    val navController = rememberNavController()
    val backStack by navController.currentBackStackEntryAsState()
    val currentRoute = backStack?.destination?.route
    val dark = androidx.compose.foundation.isSystemInDarkTheme()

    Scaffold(
        bottomBar = {
            // Immersive pages (泉 2026-11-20): the bottom tab bar
            // shows only on the four tab roots — species detail
            // and the full player get the whole screen.
            val tabRoutes = Tabs.map { it.route }
            androidx.compose.animation.AnimatedVisibility(
                visible = currentRoute in tabRoutes,
                enter = androidx.compose.animation.slideInVertically { it },
                exit = androidx.compose.animation.slideOutVertically { it },
            ) {
            NavigationBar(containerColor = BirdsColors.card(dark)) {
                Tabs.forEach { tab ->
                    NavigationBarItem(
                        selected = currentRoute == tab.route,
                        onClick = {
                            navController.navigate(tab.route) {
                                popUpTo(navController.graph.findStartDestination().id) { saveState = true }
                                launchSingleTop = true
                                restoreState = true
                            }
                        },
                        icon = { Icon(tab.icon, contentDescription = null) },
                        label = { Text(stringResource(tab.labelRes), fontSize = 11.sp) },
                        colors = NavigationBarItemDefaults.colors(
                            selectedIconColor = BirdsColors.mossDeep(dark),
                            selectedTextColor = BirdsColors.ink(dark),
                            indicatorColor = BirdsColors.mossTint(dark),
                            unselectedIconColor = BirdsColors.inkSub(dark),
                            unselectedTextColor = BirdsColors.inkSub(dark),
                        ),
                    )
                }
            }
            }
        },
    ) { padding ->
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(BirdsColors.pageBrush(dark))
                .padding(padding),
        ) {
            NavHost(navController = navController, startDestination = "discover") {
                composable("discover") {
                    DiscoverScreen(
                        app,
                        onOpenSpecies = { id -> navController.navigate("species/$id") },
                        onGoGuide = {
                            navController.navigate("guide") {
                                popUpTo(navController.graph.findStartDestination().id) { saveState = true }
                                launchSingleTop = true
                                restoreState = true
                            }
                        },
                    )
                }
                composable("guide") {
                    GuideScreen(app) { id -> navController.navigate("species/$id") }
                }
                composable("quiz") {
                    QuizScreen(app) { id -> navController.navigate("species/$id") }
                }
                composable("profile") {
                    ProfileScreen(
                        app,
                        onOpenSpecies = { id -> navController.navigate("species/$id") },
                        onOpenLifeList = { navController.navigate("lifelist") },
                    )
                }
                composable("lifelist") {
                    LifeListScreen(
                        app,
                        onBack = { navController.popBackStack() },
                        onOpenSpecies = { id -> navController.navigate("species/$id") },
                        onGoGuide = {
                            navController.navigate("guide") {
                                popUpTo(navController.graph.findStartDestination().id) { saveState = true }
                                launchSingleTop = true
                                restoreState = true
                            }
                        },
                    )
                }
                composable("player") {
                    PlayerScreen(app) { navController.popBackStack() }
                }
                composable("species/{id}") { entry ->
                    val id = entry.arguments?.getString("id") ?: return@composable
                    SpeciesDetailScreen(
                        app, id,
                        onBack = { navController.popBackStack() },
                        onOpenPlayer = { call, summary ->
                            PlayerHandoff.call = call
                            PlayerHandoff.species = summary
                            navController.navigate("player")
                        },
                        onOpenSpecies = { id2 -> navController.navigate("species/$id2") },
                    )
                }
            }
        }
    }
}

@Composable
private fun PlaceholderTab(icon: ImageVector) {
    val dark = androidx.compose.foundation.isSystemInDarkTheme()
    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Icon(icon, contentDescription = null, modifier = Modifier.size(44.dp), tint = BirdsColors.inkSub(dark))
            Spacer(Modifier.height(10.dp))
            Text(
                stringResource(R.string.coming_soon),
                color = BirdsColors.inkSub(dark), fontSize = 14.sp, fontWeight = FontWeight.Medium,
            )
        }
    }
}
