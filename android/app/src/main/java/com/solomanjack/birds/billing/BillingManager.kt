package com.solomanjack.birds.billing

import android.app.Activity
import android.content.Context
import com.android.billingclient.api.AcknowledgePurchaseParams
import com.android.billingclient.api.BillingClient
import com.android.billingclient.api.BillingClientStateListener
import com.android.billingclient.api.BillingFlowParams
import com.android.billingclient.api.BillingResult
import com.android.billingclient.api.PendingPurchasesParams
import com.android.billingclient.api.ProductDetails
import com.android.billingclient.api.Purchase
import com.android.billingclient.api.PurchasesUpdatedListener
import com.android.billingclient.api.QueryProductDetailsParams
import com.android.billingclient.api.QueryPurchasesParams
import com.solomanjack.birds.data.EntitlementStore
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

/**
 * Play Billing 骨架（付费墙第一期，2026-11-22）：连接、查询一次性
 * 买断商品、拉起购买、确认购买、恢复购买，全部接通到
 * EntitlementStore；UI 侧（PaywallDialog）只观察状态流。
 *
 * TODO（待 Play 后台建商品后联调）：Play Console 里建一次性商品
 * `alcedo_full`（首发 $4.99，后续涨到 $9.99，泉 2026-11-22 拍板）
 * 后，用测试账号在真机走通 queryProductDetails → launchBillingFlow
 * → 回调 → acknowledge 全链路。在此之前查不到商品是预期行为：
 * status = UNAVAILABLE，付费墙主按钮显示「暂不可购买」并禁用。
 */
class BillingManager(
    context: Context,
    private val entitlements: EntitlementStore,
) {
    enum class Status { CONNECTING, READY, UNAVAILABLE }

    private val _status = MutableStateFlow(Status.CONNECTING)
    val status: StateFlow<Status> = _status.asStateFlow()

    private val _productDetails = MutableStateFlow<ProductDetails?>(null)
    val productDetails: StateFlow<ProductDetails?> = _productDetails.asStateFlow()

    private val purchasesListener = PurchasesUpdatedListener { result, purchases ->
        if (result.responseCode == BillingClient.BillingResponseCode.OK &&
            purchases != null
        ) {
            purchases.forEach(::handlePurchase)
        }
    }

    private val client: BillingClient =
        BillingClient.newBuilder(context.applicationContext)
            .setListener(purchasesListener)
            .enablePendingPurchases(
                PendingPurchasesParams.newBuilder()
                    .enableOneTimeProducts()
                    .build()
            )
            .build()

    /** Idempotent: safe to call every time the paywall opens. */
    fun connect() {
        if (entitlements.isUnlocked()) return
        if (client.isReady) {
            queryProduct()
            return
        }
        _status.value = Status.CONNECTING
        client.startConnection(object : BillingClientStateListener {
            override fun onBillingSetupFinished(result: BillingResult) {
                if (result.responseCode == BillingClient.BillingResponseCode.OK) {
                    queryProduct()
                    // Silent entitlement re-check on every connect:
                    // a purchase made on another device / a reinstall
                    // restores itself without a manual restore tap.
                    restore()
                } else {
                    _status.value = Status.UNAVAILABLE
                }
            }

            override fun onBillingServiceDisconnected() {
                // Skeleton: no retry loop yet; the next connect()
                // call (next paywall open) retries.
                _status.value = Status.UNAVAILABLE
            }
        })
    }

    private fun queryProduct() {
        val params = QueryProductDetailsParams.newBuilder()
            .setProductList(
                listOf(
                    QueryProductDetailsParams.Product.newBuilder()
                        .setProductId(PRODUCT_ID)
                        .setProductType(BillingClient.ProductType.INAPP)
                        .build()
                )
            )
            .build()
        client.queryProductDetailsAsync(params) { result, detailsList ->
            val details = if (
                result.responseCode == BillingClient.BillingResponseCode.OK
            ) {
                detailsList.firstOrNull()
            } else {
                null
            }
            _productDetails.value = details
            _status.value = if (details != null) Status.READY else Status.UNAVAILABLE
        }
    }

    /** Launch the Play purchase sheet. No-op until a product is loaded. */
    fun buy(activity: Activity) {
        val details = _productDetails.value ?: return
        val params = BillingFlowParams.newBuilder()
            .setProductDetailsParamsList(
                listOf(
                    BillingFlowParams.ProductDetailsParams.newBuilder()
                        .setProductDetails(details)
                        .build()
                )
            )
            .build()
        client.launchBillingFlow(activity, params)
    }

    /**
     * Restore （恢复购买）: re-query owned purchases; a hit on
     * `alcedo_full` unlocks via the same handlePurchase path.
     * Skeleton-level: relies on Play's local purchase cache; final
     * 联调 waits on the Play Console product existing (see class doc).
     */
    fun restore() {
        if (!client.isReady) {
            connect()
            return
        }
        val params = QueryPurchasesParams.newBuilder()
            .setProductType(BillingClient.ProductType.INAPP)
            .build()
        client.queryPurchasesAsync(params) { result, purchases ->
            if (result.responseCode == BillingClient.BillingResponseCode.OK) {
                purchases.forEach(::handlePurchase)
            }
        }
    }

    private fun handlePurchase(purchase: Purchase) {
        if (purchase.purchaseState != Purchase.PurchaseState.PURCHASED) return
        if (PRODUCT_ID !in purchase.products) return
        if (!purchase.isAcknowledged) {
            val params = AcknowledgePurchaseParams.newBuilder()
                .setPurchaseToken(purchase.purchaseToken)
                .build()
            client.acknowledgePurchase(params) {
                // Skeleton: acknowledgement result not surfaced;
                // Play retries delivery until acknowledged.
            }
        }
        entitlements.setUnlocked(true)
    }

    companion object {
        const val PRODUCT_ID = "alcedo_full"
    }
}
