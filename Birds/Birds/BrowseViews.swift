import SwiftUI

struct TaxonRow: View {
    let group: TaxonGroup
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(group.displayName).font(.body)
                Text(group.nameEn).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text("\(group.count) 种").font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct SpeciesRow: View {
    let species: SpeciesSummary
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(species.displayName).font(.body)
            Text("\(species.nameEn) · \(species.scientificName)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

struct BrowseView: View {
    let db: BirdDatabase
    @State private var searchText = ""

    var body: some View {
        NavigationStack {
            Group {
                if searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                    List(db.orderGroups()) { order in
                        NavigationLink {
                            FamilyListView(db: db, order: order)
                        } label: {
                            TaxonRow(group: order)
                        }
                    }
                } else {
                    List(db.search(searchText)) { sp in
                        NavigationLink {
                            SpeciesDetailView(db: db, speciesId: sp.id)
                        } label: {
                            SpeciesRow(species: sp)
                        }
                    }
                }
            }
            .navigationTitle("图鉴")
            .searchable(text: $searchText, prompt: "中文名 / 英文名 / 学名 / 拼音")
        }
    }
}

struct FamilyListView: View {
    let db: BirdDatabase
    let order: TaxonGroup

    var body: some View {
        List(db.familyGroups(orderEn: order.nameEn)) { family in
            NavigationLink {
                SpeciesListView(db: db, family: family)
            } label: {
                TaxonRow(group: family)
            }
        }
        .navigationTitle(order.displayName)
    }
}

struct SpeciesListView: View {
    let db: BirdDatabase
    let family: TaxonGroup

    var body: some View {
        List(db.species(inFamily: family.nameEn)) { sp in
            NavigationLink {
                SpeciesDetailView(db: db, speciesId: sp.id)
            } label: {
                SpeciesRow(species: sp)
            }
        }
        .navigationTitle(family.displayName)
    }
}
