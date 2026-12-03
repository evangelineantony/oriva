# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/core/app_constants.gd
# Description: Global application constants, display standards & system enumerations
# ==============================================================================
class_name AppConstants
extends RefCounted

const APP_NAME := "ORYVA"
const APP_SUBTITLE := "Visual Performance System"
const APP_VERSION := "1.0.0"

# ==============================================================================
# DEVELOPER / TEST MODE TOGGLE
# When true, enables the temporary Module Switcher allowing direct jumps between all 10 modules.
# When false, completely removes all testing UI for a pure participant assessment flow.
# ==============================================================================
const ENABLE_MODULE_TEST_MODE: bool = true

# ==============================================================================
# CENTRALIZED 60:30:10 VANTA UI THEME PALETTE TOKENS
# ==============================================================================
# 60% - Volcanic Black (Main Colour): Backgrounds, large surfaces, navigation
const THEME_COLOR_PRIMARY := Color("#111315")         # --color-primary: #111315
const THEME_COLOR_HEADER := Color("#15181B")          # Subtle elevated header surface
const THEME_COLOR_SURFACE_DARK := Color("#0D0F11")    # Deep subheader / recessed surface

# 30% - Pewter Mist (Secondary Colour): Panels, cards, secondary buttons, charts
const THEME_COLOR_SECONDARY := Color("#C9CECB")       # --color-secondary: #C9CECB
const THEME_COLOR_SECONDARY_HOVER := Color("#DCE0DE") # Pewter Mist hover state
const THEME_COLOR_SECONDARY_PRESSED := Color("#AEB5B1") # Pewter Mist pressed state
const THEME_COLOR_CARD_BG := Color("#1C2023")         # Elevated dark charcoal-pewter card surface
const THEME_COLOR_CARD_SUB_BG := Color("#262B2E")     # Secondary sub-card / tile surface

# 10% - Venom Green (Accent Colour): Primary CTAs, focus, progress, highlights
const THEME_COLOR_ACCENT := Color("#A8D936")          # --color-accent: #A8D936
const THEME_COLOR_ACCENT_HOVER := Color("#B8E452")    # Venom Green hover state
const THEME_COLOR_ACCENT_PRESSED := Color("#8AB822")  # Venom Green pressed state

# Neutral Text Colours (Readability & Contrast)
const THEME_TEXT_PRIMARY := Color("#F8FAFC")          # White primary headings & text
const THEME_TEXT_BODY := Color("#C9CECB")             # Pewter Mist body text
const THEME_TEXT_MUTED := Color("#959B98")            # Muted neutral grey supporting labels

# ==============================================================================
# GLOBAL GAMEPLAY DESIGN STANDARD
# ==============================================================================
# 1. Pure black background across all assessment gameplay modules
const COLOR_GAMEPLAY_BG := Color(0.0, 0.0, 0.0, 1.0) # #000000

# 2. Neon Target Palette
const COLOR_NEON_CYAN   := Color(0.0, 0.941, 1.0, 1.0)    # #00F0FF
const COLOR_NEON_VIOLET := Color(0.741, 0.0, 1.0, 1.0)    # #BD00FF
const COLOR_NEON_GREEN  := Color(0.0, 1.0, 0.4, 1.0)      # #00FF66
const COLOR_NEON_PINK   := Color(1.0, 0.0, 0.498, 1.0)    # #FF007F
const COLOR_NEON_BLUE   := Color(0.161, 0.475, 1.0, 1.0)  # #2979FF

# 3. Scientific Calibration & Stimuli Rendering Standards
# - Strictly NO glow, bloom, or blur on calibrated assessment stimuli
# - Sharp, well-defined target boundaries for accurate perceptual measurement
# - Controlled luminance steps against pure black (#000000)
const CALIBRATED_CONTRAST_HIGH   := 1.00  # 100% Luminance (Introductory Level 1)
const CALIBRATED_CONTRAST_MEDIUM := 0.45  # 45% Luminance (Intermediate Level 2)
const CALIBRATED_CONTRAST_LOW    := 0.12  # 12% Luminance Sensory Threshold (Advanced Level 3)

# Display & Touchscreen Standards
const TARGET_VIEWPORT_WIDTH := 1920
const TARGET_VIEWPORT_HEIGHT := 1080
const MIN_TOUCH_TARGET_SIZE := Vector2(48, 48)

# User Roles
enum UserRole {
	ADMINISTRATOR,
	CLINICIAN,
	ATHLETE,
	GUEST
}

# 10-Module Assessment Battery Architecture
enum AssessmentModule {
	CONTRAST_SENSITIVITY,
	VISUAL_CLARITY,
	DEPTH_PERCEPTION,
	NEAR_FAR_QUICKNESS,
	TARGET_CAPTURE,
	PERCEPTION_SPAN,
	EYE_HAND_COORDINATION,
	GO_NO_GO,
	DYNAMIC_VISUAL_ACUITY,
	TRACKING_ACCURACY
}
