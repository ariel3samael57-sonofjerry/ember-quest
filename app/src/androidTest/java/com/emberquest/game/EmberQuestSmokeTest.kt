package com.emberquest.game

import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import org.junit.Rule
import org.junit.Test

class EmberQuestSmokeTest {
    @get:Rule val compose = createAndroidComposeRule<MainActivity>()

    @Test fun appShowsTitleAndBattleControls() {
        compose.onNodeWithText("EMBER QUEST").assertIsDisplayed()
        compose.onNodeWithText("⚔ Attack").assertIsDisplayed()
        compose.onNodeWithText("Settings").performClick()
        compose.onNodeWithText("Critical chance · 15%").assertIsDisplayed()
    }

    @Test fun craftingTabShowsNewRecipes() {
        compose.onNodeWithText("Crafting").performClick()
        compose.onNodeWithText("❄ Frostward Charm · LEGENDARY").assertIsDisplayed()
        compose.onNodeWithText("⚡ Stormcaller Edge · LEGENDARY").assertIsDisplayed()
        compose.onNodeWithText("🌪 Windrunner Mantle · EPIC").assertIsDisplayed()
    }
}
