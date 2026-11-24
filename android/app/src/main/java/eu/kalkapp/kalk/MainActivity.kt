package eu.kalkapp.kalk

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import eu.kalkapp.kalk.engine.AppMode
import eu.kalkapp.kalk.ui.*
import eu.kalkapp.kalk.viewmodel.KalkViewModel

class MainActivity : ComponentActivity() {

    private val vm: KalkViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            val p = vm.theme.palette
            SideEffect {
                val barStyle = if (p.isDark) {
                    SystemBarStyle.dark(android.graphics.Color.TRANSPARENT)
                } else {
                    SystemBarStyle.light(android.graphics.Color.TRANSPARENT, android.graphics.Color.TRANSPARENT)
                }
                enableEdgeToEdge(statusBarStyle = barStyle, navigationBarStyle = barStyle)
            }

            BoxWithConstraints(
                modifier = Modifier
                    .fillMaxSize()
                    .background(p.background)
            ) {
                // Automatic detection for Galaxy Z Flip5 3.4" Cover Screen (Flex Window)
                val isCoverScreen = maxWidth < 400.dp && maxHeight < 430.dp

                if (isCoverScreen) {
                    CoverScreenCalculator(vm = vm)
                } else {
                    KalkFullApp(vm = vm)
                }

                // Floating Toast notification
                AnimatedVisibility(
                    visible = vm.toastMessage != null,
                    enter = fadeIn(),
                    exit = fadeOut(),
                    modifier = Modifier
                        .align(Alignment.TopCenter)
                        .statusBarsPadding()
                        .padding(top = 56.dp)
                ) {
                    Box(
                        modifier = Modifier
                            .clip(CircleShape)
                            .background(p.surfaceElevated)
                            .border(1.dp, p.accent.copy(alpha = 0.5f), CircleShape)
                            .padding(horizontal = 16.dp, vertical = 8.dp)
                    ) {
                        Text(
                            text = vm.toastMessage.orEmpty(),
                            color = p.ink,
                            fontSize = 13.sp,
                            fontWeight = FontWeight.SemiBold
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun KalkFullApp(vm: KalkViewModel) {
    val p = vm.theme.palette
    val hu = vm.hu

    Column(
        modifier = Modifier
            .fillMaxSize()
            .systemBarsPadding()
    ) {
        // Top Header matching iOS ContentView 1:1
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 14.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            // Left: KalkMark + Active Mode Title
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                KalkMark(top = p.inkSecondary, bottom = p.accent, size = 26.dp)
                val modeTitle = when (vm.mode) {
                    AppMode.SIMPLE -> if (hu) "Számol" else "Calc"
                    AppMode.CALCULATOR -> if (hu) "Szalag" else "Tape"
                    AppMode.FX -> if (hu) "Árfolyam" else "FX"
                    AppMode.SHEETS -> if (hu) "Lapok" else "Sheets"
                }
                Text(
                    text = modeTitle,
                    color = p.ink,
                    fontSize = 19.sp,
                    fontWeight = FontWeight.ExtraBold,
                    letterSpacing = (-0.3).sp
                )
            }

            // Right: 4-mode capsule switcher + ✨ AI + ⚙️ Settings
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(7.dp)
            ) {
                // 4-icon capsule switcher
                Row(
                    modifier = Modifier
                        .height(36.dp)
                        .clip(CircleShape)
                        .background(p.surface)
                        .border(1.dp, p.border, CircleShape)
                        .padding(3.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(2.dp)
                ) {
                    val modes = listOf(
                        AppMode.SIMPLE to KalkGlyph.MODE_SIMPLE,
                        AppMode.CALCULATOR to KalkGlyph.MODE_TAPE,
                        AppMode.FX to KalkGlyph.MODE_FX,
                        AppMode.SHEETS to KalkGlyph.MODE_SHEETS
                    )
                    modes.forEach { (m, glyph) ->
                        val active = vm.mode == m
                        Box(
                            modifier = Modifier
                                .height(30.dp)
                                .widthIn(min = 34.dp)
                                .clip(CircleShape)
                                .background(if (active) p.accent else Color.Transparent)
                                .clickable { vm.mode = m }
                                .padding(horizontal = 8.dp),
                            contentAlignment = Alignment.Center
                        ) {
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(3.dp)
                            ) {
                                KalkVectorIcon(
                                    glyph = glyph,
                                    tint = if (active) p.accentInk else p.inkSecondary,
                                    size = 15.dp
                                )
                                if (m == AppMode.SHEETS && vm.sheets.isNotEmpty()) {
                                    Text(
                                        text = vm.sheets.size.toString(),
                                        color = if (active) p.accentInk else p.inkMuted,
                                        fontSize = 10.sp,
                                        fontFamily = FontFamily.Monospace,
                                        fontWeight = FontWeight.Bold
                                    )
                                }
                            }
                        }
                    }
                }

                // ✨ AI Assistant button
                Box(
                    modifier = Modifier
                        .size(36.dp)
                        .clip(CircleShape)
                        .background(p.accentSoft)
                        .border(1.dp, p.accent.copy(alpha = 0.35f), CircleShape)
                        .clickable { vm.showAIAssistant = true },
                    contentAlignment = Alignment.Center
                ) {
                    KalkVectorIcon(KalkGlyph.SPARKLES, p.accent, 16.dp)
                }

                // ⚙️ Settings button
                Box(
                    modifier = Modifier
                        .size(36.dp)
                        .clip(CircleShape)
                        .background(p.surface)
                        .border(1.dp, p.border, CircleShape)
                        .clickable { vm.showSettings = true },
                    contentAlignment = Alignment.Center
                ) {
                    KalkVectorIcon(KalkGlyph.GEAR, p.inkSecondary, 16.dp)
                }
            }
        }

        // Active Mode Screen
        Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
            when (vm.mode) {
                AppMode.SIMPLE -> SimpleCalculatorScreen(vm = vm)
                AppMode.CALCULATOR -> TapeCalculatorScreen(vm = vm)
                AppMode.FX -> FXScreen(vm = vm)
                AppMode.SHEETS -> SheetsScreen(vm = vm)
            }
        }
    }

    if (vm.showAIAssistant) {
        AIAssistantModal(vm = vm, onDismiss = { vm.showAIAssistant = false })
    }
    if (vm.showAIImport) {
        AIImportModal(vm = vm, onDismiss = { vm.showAIImport = false })
    }
    if (vm.showSettings) {
        SettingsModal(vm = vm, onDismiss = { vm.showSettings = false })
    }
}
