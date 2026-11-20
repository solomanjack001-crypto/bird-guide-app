package com.solomanjack.birds.ui

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.KeyboardArrowUp
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.solomanjack.birds.BirdsApp
import com.solomanjack.birds.R
import com.solomanjack.birds.data.FamilyInfo
import com.solomanjack.birds.data.OrderInfo
import com.solomanjack.birds.data.SpeciesSummary
import com.solomanjack.birds.theme.BirdsColors
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

@Composable
fun GuideScreen(app: BirdsApp, onOpenSpecies: (String) -> Unit) {
    val repo = remember { app.repository() }
    val scope = rememberCoroutineScope()

    var orders by remember { mutableStateOf<List<OrderInfo>>(emptyList()) }
    var selectedOrder by remember { mutableStateOf<OrderInfo?>(null) }
    var families by remember { mutableStateOf<List<FamilyInfo>>(emptyList()) }
    var expanded by remember { mutableStateOf<String?>(null) }
    val familySpecies = remember { mutableStateMapOf<String, List<SpeciesSummary>>() }

    var query by remember { mutableStateOf("") }
    var results by remember { mutableStateOf<List<SpeciesSummary>>(emptyList()) }

    LaunchedEffect(Unit) {
        withContext(Dispatchers.IO) {
            orders = repo.orders()
            selectedOrder = orders.firstOrNull()
        }
    }
    LaunchedEffect(selectedOrder) {
        val order = selectedOrder ?: return@LaunchedEffect
        withContext(Dispatchers.IO) {
            families = repo.families(order.en)
            expanded = families.firstOrNull()?.en
            expanded?.let { fam ->
                familySpecies[fam] = repo.speciesByFamily(fam)
            }
        }
    }
    LaunchedEffect(query) {
        if (query.isBlank()) {
            results = emptyList()
            return@LaunchedEffect
        }
        withContext(Dispatchers.IO) { results = repo.search(query.trim()) }
    }

    Column(Modifier.fillMaxSize()) {
        OutlinedTextField(
            value = query,
            onValueChange = { query = it },
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 10.dp),
            placeholder = { Text(stringResource(R.string.search_hint)) },
            leadingIcon = { Icon(Icons.Filled.Search, contentDescription = null) },
            singleLine = true,
        )

        if (query.isNotBlank()) {
            LazyColumn(Modifier.fillMaxSize()) {
                items(results, key = { it.id }) { sp ->
                    SpeciesRow(sp) { onOpenSpecies(sp.id) }
                }
            }
            return@Column
        }

        LazyRow(
            contentPadding = PaddingValues(horizontal = 16.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            items(orders, key = { it.en }) { order ->
                FilterChip(
                    selected = selectedOrder?.en == order.en,
                    onClick = { selectedOrder = order },
                    label = { Text(order.display) },
                )
            }
        }
        Spacer(Modifier.height(6.dp))

        LazyColumn(Modifier.fillMaxSize()) {
            items(families, key = { it.en }) { family ->
                val isOpen = expanded == family.en
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clickable {
                            expanded = if (isOpen) null else family.en
                            if (!isOpen && familySpecies[family.en] == null) {
                                scope.launch {
                                    val list = withContext(Dispatchers.IO) { repo.speciesByFamily(family.en) }
                                    familySpecies[family.en] = list
                                }
                            }
                        }
                        .padding(horizontal = 16.dp, vertical = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(Modifier.weight(1f)) {
                        Text(family.display, fontSize = 16.5.sp, fontWeight = FontWeight.ExtraBold, color = BirdsColors.Ink)
                        Text(family.en, fontSize = 12.sp, color = BirdsColors.Sub)
                    }
                    Text("${family.speciesCount}", fontSize = 12.5.sp, color = BirdsColors.Sub)
                    Icon(
                        if (isOpen) Icons.Filled.KeyboardArrowUp else Icons.Filled.KeyboardArrowDown,
                        contentDescription = null, tint = BirdsColors.Sub,
                    )
                }
                if (isOpen) {
                    val list = familySpecies[family.en] ?: emptyList()
                    list.forEach { sp ->
                        SpeciesRow(sp) { onOpenSpecies(sp.id) }
                    }
                }
            }
        }
    }
}
