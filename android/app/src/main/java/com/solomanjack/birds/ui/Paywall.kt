package com.solomanjack.birds.ui

import android.app.Activity
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.solomanjack.birds.BirdsApp
import com.solomanjack.birds.R
import com.solomanjack.birds.theme.BirdsColors

/**
 * Paywall UI （付费墙第一期，2026-11-22): the lock card shown on
 * gated species pages + the purchase dialog. Purchase itself runs
 * through BillingManager (Play Billing skeleton); the unlock state
 * lives in EntitlementStore, so a successful purchase flips every
 * surface at once.
 */

/** Lock card: replaces / accompanies gated media on the detail page. */
@Composable
fun MediaLockedCard(onUnlock: () -> Unit, modifier: Modifier = Modifier) {
    val dark = isSystemInDarkTheme()
    GlassCard(modifier.fillMaxWidth(), radius = 20) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(18.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(7.dp),
        ) {
            Icon(
                Icons.Filled.Lock, contentDescription = null,
                tint = BirdsColors.mossDeep(dark),
                modifier = Modifier.size(26.dp),
            )
            Text(
                stringResource(R.string.paywall_media_locked),
                fontSize = 14.5.sp, fontWeight = FontWeight.SemiBold,
                color = BirdsColors.ink(dark),
                textAlign = TextAlign.Center,
            )
            Text(
                stringResource(R.string.paywall_free_note),
                fontSize = 12.sp,
                color = BirdsColors.inkSub(dark),
                textAlign = TextAlign.Center,
            )
            Button(
                onClick = onUnlock,
                colors = ButtonDefaults.buttonColors(
                    containerColor = BirdsColors.mossDeep(dark)),
                modifier = Modifier.padding(top = 4.dp),
            ) { Text(stringResource(R.string.paywall_unlock)) }
        }
    }
}

/**
 * Purchase dialog (AlertDialog, same pattern as the Profile feedback
 * dialog). Connects Billing on open; while the Play product
 * `alcedo_full` cannot be loaded the main button shows
 * paywall_unavailable and stays disabled (expected until the product
 * exists in Play Console — see BillingManager's TODO).
 */
@Composable
fun PaywallDialog(app: BirdsApp, onDismiss: () -> Unit) {
    val dark = isSystemInDarkTheme()
    val context = LocalContext.current
    val unlocked by app.entitlements.unlocked.collectAsState()
    val productDetails by app.billing.productDetails.collectAsState()

    LaunchedEffect(Unit) { app.billing.connect() }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(stringResource(R.string.paywall_title)) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                if (unlocked) {
                    Text(
                        stringResource(R.string.paywall_unlocked),
                        fontSize = 14.sp, color = BirdsColors.ink(dark),
                    )
                } else {
                    Text(
                        stringResource(R.string.paywall_buyout_note),
                        fontSize = 14.sp, color = BirdsColors.ink(dark),
                        lineHeight = 20.sp,
                    )
                    productDetails?.oneTimePurchaseOfferDetails
                        ?.formattedPrice?.let { price ->
                            Text(
                                price,
                                fontSize = 20.sp, fontWeight = FontWeight.ExtraBold,
                                color = BirdsColors.mossDeep(dark),
                            )
                        }
                }
            }
        },
        confirmButton = {
            if (unlocked) {
                TextButton(onClick = onDismiss) {
                    Text(stringResource(R.string.cancel))
                }
            } else {
                Button(
                    enabled = productDetails != null,
                    onClick = {
                        (context as? Activity)?.let { app.billing.buy(it) }
                    },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = BirdsColors.mossDeep(dark)),
                ) {
                    Text(
                        stringResource(
                            if (productDetails != null) R.string.paywall_unlock
                            else R.string.paywall_unavailable
                        )
                    )
                }
            }
        },
        dismissButton = {
            if (!unlocked) {
                TextButton(onClick = { app.billing.restore() }) {
                    Text(stringResource(R.string.paywall_restore))
                }
            }
        },
    )
}
