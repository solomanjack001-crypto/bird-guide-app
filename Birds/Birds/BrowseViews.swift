import SwiftUI

/// Families of one order (pushed from 发现 → 分类速览）.
struct OrderFamiliesPage: View {
    let db: BirdDatabase
    let order: TaxonGroup

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 8) {
                ForEach(db.familyGroups(orderEn: order.nameEn)) { family in
                    NavigationLink {
                        FamilySpeciesPage(db: db, family: family)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(family.displayName)
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(Color.ink)
                                Text(family.nameEn)
                                    .font(.caption)
                                    .foregroundStyle(Color.inkSub)
                            }
                            Spacer()
                            Text("\(family.count) 种")
                                .font(.caption)
                                .foregroundStyle(Color.inkSub)
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(Color.inkSub)
                        }
                        .padding(12)
                        .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .paperBackground()
        .navigationTitle(order.displayName)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// All species of one family as list cards (pushed pages).
struct FamilySpeciesPage: View {
    let db: BirdDatabase
    let family: TaxonGroup

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 8) {
                ForEach(db.species(inFamily: family.nameEn)) { sp in
                    NavigationLink {
                        SpeciesDetailView(db: db, speciesId: sp.id)
                    } label: {
                        SpeciesListRow(species: sp, db: db)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .paperBackground()
        .navigationTitle(family.displayName)
        .navigationBarTitleDisplayMode(.inline)
    }
}
