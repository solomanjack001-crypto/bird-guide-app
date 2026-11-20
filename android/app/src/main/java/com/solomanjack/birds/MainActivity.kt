package com.solomanjack.birds

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import com.solomanjack.birds.theme.BirdsTheme
import com.solomanjack.birds.ui.RootScreen

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Swap the launch splash theme for the app theme before drawing.
        setTheme(R.style.Theme_Birds)
        enableEdgeToEdge()
        setContent {
            BirdsTheme {
                RootScreen()
            }
        }
    }
}
