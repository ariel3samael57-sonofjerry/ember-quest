package com.emberquest.game

import android.content.Context
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.CancellationException

private val Context.gameDataStore by preferencesDataStore(name = "ember_quest_save")

class SaveStore(private val context: Context) {
    private val saveKey = stringPreferencesKey("save_v10")
    var recoveredCorruptSave: Boolean = false
        private set
    var saveFailed: Boolean = false
        private set

    suspend fun save(state: GameState) {
        saveFailed = false
        try {
            context.gameDataStore.edit { it[saveKey] = SaveCodec.encode(state) }
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (_: Exception) {
            saveFailed = true
        }
    }

    suspend fun load(): GameState? {
        val prefs = context.gameDataStore.data.first()
        val keyNames = listOf("save_v10", "save_v9", "save_v8", "save_v7", "save_v6", "save_v5", "save_v4", "save_v3", "save_v2")
        val candidates = keyNames.mapNotNull { name -> prefs[stringPreferencesKey(name)]?.let { name to it } }
        if (candidates.isEmpty()) return null
        val chosen = candidates.firstOrNull { SaveCodec.hasReadableStructure(it.second) }
        val raw = chosen?.second ?: candidates.first().second
        recoveredCorruptSave = candidates.firstOrNull { it.first == "save_v10" }?.let { !SaveCodec.hasReadableStructure(it.second) } ?: false
        if (recoveredCorruptSave) {
            val badCurrentSave = candidates.first { it.first == "save_v10" }.second
            runCatching {
                context.gameDataStore.edit { mutablePrefs ->
                    if (badCurrentSave.length <= 100_000) mutablePrefs[stringPreferencesKey("save_corrupt_backup")] = badCurrentSave
                }
            }
        }
        val decoded = SaveCodec.decode(raw)
        if (decoded == null) {
            recoveredCorruptSave = true
            // Preserve the unreadable payload for diagnostics before the UI writes a fresh save.
            runCatching {
                context.gameDataStore.edit { mutablePrefs ->
                    val corrupt = candidates.firstOrNull { it.first == "save_v10" && !SaveCodec.hasReadableStructure(it.second) }?.second ?: raw
                    if (corrupt.length <= 100_000) mutablePrefs[stringPreferencesKey("save_corrupt_backup")] = corrupt
                }
            }
            return null
        }
        return decoded
    }
}
