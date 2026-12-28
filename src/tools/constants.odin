package tools

// >-------------------------------------------------------------------- History

HISTORY_MAX_STEPS :: 1024

// >---------------------------------------------------------------------- Gizmo

GIZMO_SIZE :: 90
GIZMO_GRAB :: 8
GIZMO_THICKNESS :: 2
GIZMO_HANDLE :: 5
GIZMO_RING_SEGMENTS :: 64

GIZMO_X :: 0xD06A6A
GIZMO_Y :: 0x7FB06F
GIZMO_Z :: 0x6A8ED0

// >------------------------------------------------------------------ Wireframe

WIRE_NEAR :: 0.01
WIRE_ALPHA :: 0.4

// >---------------------------------------------------------------------- Nudge

// Fraction of the distance to the camera per second, so things cross the screen at the same speed.
NUDGE_SPEED :: 0.5

// >------------------------------------------------------------------------- Ui

UI_FONT :: #load("../../assets/fonts/DMMono-Medium.ttf")
UI_FONT_SIZE :: 15
DRAG_SPEED :: 0.01

UI_HEADING_SCALE :: 1.35
UI_MENU_PADDING :: [2]f32{12, 10}

UI_BG :: 0x151515
UI_RAISED :: 0x1F1F1F
UI_HOVER :: 0x292929
UI_ACTIVE :: 0x333333
UI_BORDER :: 0x484848
UI_TEXT :: 0xE4E4E4
UI_GREY :: 0x808080
UI_ACCENT :: 0xB4B4B4

// Share of the panel width the inspector gives to labels.
INSPECT_LABEL_RATIO :: 0.4

UI_OUTLINER :: "Outliner"
UI_INSPECTOR :: "Inspector"
UI_HISTORY :: "History"
UI_SETTINGS :: "Settings"
