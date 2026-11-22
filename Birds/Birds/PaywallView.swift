import StoreKit
import SwiftUI

/// Full-version purchase sheet (StoreKit 2): one non-consumable
/// product (EntitlementStore.productID) unlocks every species'
/// photos and recordings forever — 一次性买断. Until the product
/// exists in App Store Connect the sheet degrades to a disabled
/// 「暂不可购买」 state instead of failing.
struct PaywallView: View {
    @EnvironmentObject var entitlement: EntitlementStore
    @Environment(\.dismiss) private var dismiss
    @State private var product: Product?
    @State private var productUnavailable = false
    @State private var purchasing = false
    @State private var restoring = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color.inkSub)
                        .frame(width: 32, height: 32)
                        .background(Color.glassFill, in: Circle())
                        .overlay(Circle().strokeBorder(Color.glassBorder, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
            }
            Spacer()
            Image(systemName: "bird")
                .font(.system(size: 52))
                .foregroundStyle(Color.moss)
            Text("完整版")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Color.ink)
                .padding(.top, 14)
            Text("一次性买断，永久解锁全部物种")
                .font(.system(size: 13.5))
                .foregroundStyle(Color.inkSub)
                .multilineTextAlignment(.center)
                .padding(.top, 6)
            content
                .padding(.top, 28)
            Spacer()
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .paperBackground()
        .task { await loadProduct() }
    }

    @ViewBuilder
    private var content: some View {
        if entitlement.unlocked {
            Label("已解锁完整版", systemImage: "checkmark.seal.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Color.mossDeep)
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(Color.mossTint, in: Capsule())
        } else if let product {
            VStack(spacing: 14) {
                Text(product.displayPrice)
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(Color.ink)
                Button {
                    Task { await purchase(product) }
                } label: {
                    Text("解锁完整版")
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(LinearGradient.cta, in: Capsule())
                        .shadow(color: Color.moss.opacity(0.4), radius: 12, y: 5)
                }
                .buttonStyle(.plain)
                .disabled(purchasing || restoring)
                restoreButton
            }
        } else if productUnavailable {
            VStack(spacing: 14) {
                Button {} label: {
                    Text("暂不可购买")
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(Color.inkSub.opacity(0.5), in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(true)
                restoreButton
            }
        } else {
            ProgressView()
                .frame(height: 60)
        }
    }

    private var restoreButton: some View {
        Button {
            Task { await restore() }
        } label: {
            Text("恢复购买")
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(Color.mossDeep)
        }
        .buttonStyle(.plain)
        .disabled(purchasing || restoring)
    }

    // MARK: - StoreKit

    private func loadProduct() async {
        guard product == nil, !productUnavailable else { return }
        do {
            let products = try await Product.products(for: [EntitlementStore.productID])
            if let found = products.first {
                product = found
            } else {
                productUnavailable = true
            }
        } catch {
            productUnavailable = true
        }
    }

    private func purchase(_ product: Product) async {
        purchasing = true
        defer { purchasing = false }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(.verified(let transaction)):
                entitlement.setUnlocked(true)
                await transaction.finish()
                dismiss()
            case .success(.unverified):
                // Unverified transactions never unlock.
                break
            case .userCancelled, .pending:
                break
            @unknown default:
                break
            }
        } catch {
            // Store / network error: stay on the sheet so the
            // user can retry.
        }
    }

    private func restore() async {
        restoring = true
        defer { restoring = false }
        try? await AppStore.sync()
        await entitlement.refreshEntitlements()
        if entitlement.unlocked { dismiss() }
    }
}
