package eu.kalkapp.kalk

import android.content.Intent
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.animation.*
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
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
        request120HzDisplayMode()
        handleWidgetDeepLink(intent)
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
                // Automatic detection for Galaxy Z Flip5 3.4" Flex Window (748x720 px = 374x360 dp)
                val isCoverScreen = maxWidth < 410.dp && maxHeight < 440.dp

                if (isCoverScreen) {
                    CoverScreenCalculator(vm = vm)
                } else {
                    KalkFullApp(vm = vm)
                }

                // iOS-style bottom pill toast notification
                AnimatedVisibility(
                    visible = vm.toastMessage != null,
                    enter = slideInVertically(
                        initialOffsetY = { it },
                        animationSpec = spring(dampingRatio = 0.78f, stiffness = 500f)
                    ) + fadeIn(tween(150)),
                    exit = slideOutVertically(
                        targetOffsetY = { it },
                        animationSpec = tween(180)
                    ) + fadeOut(tween(150)),
                    modifier = Modifier
                        .align(Alignment.BottomCenter)
                        .navigationBarsPadding()
                        .padding(bottom = 22.dp)
                ) {
                    Box(
                        modifier = Modifier
                            .shadow(12.dp, CircleShape)
                            .clip(CircleShape)
                            .background(p.ink)
                            .padding(horizontal = 16.dp, vertical = 9.dp)
                    ) {
                        Text(
                            text = vm.toastMessage.orEmpty(),
                            color = p.background,
                            fontSize = 12.sp,
                            fontFamily = FontFamily.Monospace,
                            fontWeight = FontWeight.Bold
                        )
                    }
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleWidgetDeepLink(intent)
    }

    /**
     * Unlocks 120 Hz rendering on Samsung Galaxy Z Flip5 Dynamic AMOLED 2X display.
     */
    private fun request120HzDisplayMode() {
        runCatching {
            val disp = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) display else windowManager.defaultDisplay
            val modes = disp?.supportedModes ?: return
            val fastest = modes.maxByOrNull { it.refreshRate } ?: return
            if (fastest.refreshRate >= 90f) {
                val lp = window.attributes
                lp.preferredDisplayModeId = fastest.modeId
                window.attributes = lp
            }
        }
    }

    private fun handleWidgetDeepLink(intent: Intent?) {
        val target = intent?.getStringExtra("kalk_target") ?: return
        intent.getStringExtra("kalk_prefill_calc")?.takeIf { it.isNotBlank() }?.let { expr ->
            vm.simpleInput = expr
            vm.simpleJustEvaluated = true
        }
        when (target) {
            "SIMPLE" -> vm.switchMode(AppMode.SIMPLE)
            "CALCULATOR" -> vm.switchMode(AppMode.CALCULATOR)
            "FX" -> vm.switchMode(AppMode.FX)
            "SHEETS" -> vm.switchMode(AppMode.SHEETS)
            "AI" -> vm.showAIAssistant = true
        }
    }
}

@Composable
private fun KalkFullApp(vm: KalkViewModel) {
    val p = vm.theme.palette
    val hu = vm.hu
    var gearTurns by remember { mutableIntStateOf(0) }
    val gearAngle by animateFloatAsState(
        targetValue = gearTurns * 120f,
        animationSpec = spring(dampingRatio = 0.58f, stiffness = 360f),
        label = "gearSpin"
    )

    Column(
        modifier = Modifier
            .fillMaxSize()
            .systemBarsPadding()
    ) {
        // Top Header matching iOS ContentView 1:1 with physics animations!
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 15.dp, vertical = 9.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            // Left: KalkMark + Directional Animated Mode Title
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                modifier = Modifier.weight(1f, fill = false)
            ) {
                KalkMark(top = p.ink, bottom = p.accent, size = 26.dp)

                AnimatedContent(
                    targetState = vm.mode,
                    transitionSpec = {
                        val dir = if (targetState.ordinal >= initialState.ordinal) 1 else -1
                        (slideInHorizontally(
                            initialOffsetX = { dir * (it / 2) },
                            animationSpec = spring(dampingRatio = 0.80f, stiffness = 500f)
                        ) + fadeIn(tween(180))) togetherWith
                            (slideOutHorizontally(
                                targetOffsetX = { -dir * (it / 2) },
                                animationSpec = tween(150)
                            ) + fadeOut(tween(140)))
                    },
                    label = "modeTitle"
                ) { m ->
                    val modeTitle = when (m) {
                        AppMode.SIMPLE -> if (hu) "Számol" else "Calc"
                        AppMode.CALCULATOR -> if (hu) "Szalag" else "Tape"
                        AppMode.FX -> if (hu) "Árfolyam" else "FX"
                        AppMode.SHEETS -> if (hu) "Lapok" else "Sheets"
                    }
                    Text(
                        text = modeTitle,
                        color = p.ink,
                        fontSize = 20.sp,
                        fontWeight = FontWeight.ExtraBold,
                        maxLines = 1,
                        letterSpacing = (-0.4).sp
                    )
                }
            }

            // Right: Sliding 4-mode capsule + ✨ AI + Rotating ⚙️ Settings
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(7.dp)
            ) {
                val modes = listOf(
                    AppMode.SIMPLE to KalkGlyph.MODE_SIMPLE,
                    AppMode.CALCULATOR to KalkGlyph.MODE_TAPE,
                    AppMode.FX to KalkGlyph.MODE_FX,
                    AppMode.SHEETS to KalkGlyph.MODE_SHEETS
                )
                val slotWidth = 38.dp
                val activeIndex = modes.indexOfFirst { it.first == vm.mode }.coerceAtLeast(0)
                val pillOffset by animateDpAsState(
                    targetValue = slotWidth * activeIndex,
                    animationSpec = spring(dampingRatio = 0.74f, stiffness = 480f),
                    label = "tabPill"
                )

                Box(
                    modifier = Modifier
                        .height(36.dp)
                        .clip(CircleShape)
                        .background(p.surface)
                        .border(1.dp, p.border, CircleShape)
                        .padding(3.dp)
                ) {
                    // Glowing sliding active capsule (matches iOS matchedGeometryEffect!)
                    Box(
                        modifier = Modifier
                            .offset(x = pillOffset)
                            .width(slotWidth)
                            .height(30.dp)
                            .shadow(6.dp, CircleShape, spotColor = p.accent)
                            .clip(CircleShape)
                            .background(p.accent)
                    )

                    Row(verticalAlignment = Alignment.CenterVertically) {
                        modes.forEach { (m, glyph) ->
                            val active = vm.mode == m
                            Box(
                                modifier = Modifier
                                    .width(slotWidth)
                                    .height(30.dp)
                                    .clickable(
                                        interactionSource = remember { MutableInteractionSource() },
                                        indication = null
                                    ) { vm.switchMode(m) },
                                contentAlignment = Alignment.Center
                            ) {
                                KalkVectorIcon(
                                    glyph = glyph,
                                    tint = if (active) p.accentInk else p.inkSecondary,
                                    size = 15.dp
                                )
                            }
                        }
                    }
                }

                // ✨ AI Assistant button
                Box(
                    modifier = Modifier
                        .size(34.dp)
                        .clip(CircleShape)
                        .background(p.accentSoft)
                        .border(1.dp, p.accent.copy(alpha = 0.38f), CircleShape)
                        .kalkKeyClickable(0.88f) { vm.showAIAssistant = true },
                    contentAlignment = Alignment.Center
                ) {
                    KalkVectorIcon(KalkGlyph.SPARKLES, p.accent, 15.dp)
                }

                // ⚙️ Settings button with spring +120° rotation!
                Box(
                    modifier = Modifier
                        .size(34.dp)
                        .clip(CircleShape)
                        .background(p.surface)
                        .border(1.dp, p.border, CircleShape)
                        .kalkKeyClickable(0.88f) {
                            gearTurns++
                            vm.showSettings = true
                        },
                    contentAlignment = Alignment.Center
                ) {
                    Box(modifier = Modifier.rotate(gearAngle)) {
                        KalkVectorIcon(KalkGlyph.GEAR, p.inkSecondary, 16.dp)
                    }
                }
            }
        }

        // Directional Physics Tab View Transition!
        AnimatedContent(
            targetState = vm.mode,
            transitionSpec = {
                val dir = if (targetState.ordinal >= initialState.ordinal) 1 else -1
                (slideInHorizontally(
                    initialOffsetX = { dir * (it / 4) },
                    animationSpec = spring(dampingRatio = 0.84f, stiffness = 460f)
                ) + fadeIn(tween(200))) togetherWith
                    (slideOutHorizontally(
                        targetOffsetX = { -dir * (it / 5) },
                        animationSpec = tween(170)
                    ) + fadeOut(tween(150)))
            },
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth(),
            label = "kalkTabBody"
        ) { currentMode ->
            when (currentMode) {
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
