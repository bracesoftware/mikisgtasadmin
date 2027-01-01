---------------------------------------------------------
-- MGSA VIRTUAL KEY CODES (VK)
---------------------------------------------------------

MGSA_KEY_BACKSPACE   = 0x08
MGSA_KEY_TAB         = 0x09
MGSA_KEY_ENTER       = 0x0D
MGSA_KEY_SHIFT       = 0x10
MGSA_KEY_CTRL        = 0x11
MGSA_KEY_ALT         = 0x12
MGSA_KEY_PAUSE       = 0x13
MGSA_KEY_CAPSLOCK    = 0x14
MGSA_KEY_ESC         = 0x1B
MGSA_KEY_SPACE       = 0x20
MGSA_KEY_LMB = 0x01
MGSA_KEY_RMB = 0x02

MGSA_KEY_0 = 0x30
MGSA_KEY_1 = 0x31
MGSA_KEY_2 = 0x32
MGSA_KEY_3 = 0x33
MGSA_KEY_4 = 0x34
MGSA_KEY_5 = 0x35
MGSA_KEY_6 = 0x36
MGSA_KEY_7 = 0x37
MGSA_KEY_8 = 0x38
MGSA_KEY_9 = 0x39

MGSA_KEY_A = 0x41
MGSA_KEY_B = 0x42
MGSA_KEY_C = 0x43
MGSA_KEY_D = 0x44
MGSA_KEY_E = 0x45
MGSA_KEY_F = 0x46
MGSA_KEY_G = 0x47
MGSA_KEY_H = 0x48
MGSA_KEY_I = 0x49
MGSA_KEY_J = 0x4A
MGSA_KEY_K = 0x4B
MGSA_KEY_L = 0x4C
MGSA_KEY_M = 0x4D
MGSA_KEY_N = 0x4E
MGSA_KEY_O = 0x4F
MGSA_KEY_P = 0x50
MGSA_KEY_Q = 0x51
MGSA_KEY_R = 0x52
MGSA_KEY_S = 0x53
MGSA_KEY_T = 0x54
MGSA_KEY_U = 0x55
MGSA_KEY_V = 0x56
MGSA_KEY_W = 0x57
MGSA_KEY_X = 0x58
MGSA_KEY_Y = 0x59
MGSA_KEY_Z = 0x5A

MGSA_KEY_F1  = 0x70
MGSA_KEY_F2  = 0x71
MGSA_KEY_F3  = 0x72
MGSA_KEY_F4  = 0x73
MGSA_KEY_F5  = 0x74
MGSA_KEY_F6  = 0x75
MGSA_KEY_F7  = 0x76
MGSA_KEY_F8  = 0x77
MGSA_KEY_F9  = 0x78
MGSA_KEY_F10 = 0x79
MGSA_KEY_F11 = 0x7A
MGSA_KEY_F12 = 0x7B

MGSA_KEY_INSERT    = 0x2D
MGSA_KEY_DELETE    = 0x2E
MGSA_KEY_HOME      = 0x24
MGSA_KEY_END       = 0x23
MGSA_KEY_PAGEUP    = 0x21
MGSA_KEY_PAGEDOWN  = 0x22
MGSA_KEY_LEFT      = 0x25
MGSA_KEY_UP        = 0x26
MGSA_KEY_RIGHT     = 0x27
MGSA_KEY_DOWN      = 0x28

MGSA_KEY_NUMPAD0 = 0x60
MGSA_KEY_NUMPAD1 = 0x61
MGSA_KEY_NUMPAD2 = 0x62
MGSA_KEY_NUMPAD3 = 0x63
MGSA_KEY_NUMPAD4 = 0x64
MGSA_KEY_NUMPAD5 = 0x65
MGSA_KEY_NUMPAD6 = 0x66
MGSA_KEY_NUMPAD7 = 0x67
MGSA_KEY_NUMPAD8 = 0x68
MGSA_KEY_NUMPAD9 = 0x69

MGSA_KEY_LSHIFT = 0xA0
MGSA_KEY_RSHIFT = 0xA1
MGSA_KEY_LCTRL  = 0xA2
MGSA_KEY_RCTRL  = 0xA3
MGSA_KEY_LALT   = 0xA4
MGSA_KEY_RALT   = 0xA5

MGSA_GAME_KEY_CODES = {
    ONFOOT = {
        GOLEFT             = 0,  -- / GORIGHT (-128 / 128)
        GOFORWARD          = 1,  -- / GOBACK (-128 / 128)
        ANSWERPHONE        = 2,
        CYCLEWEAPONLEFT    = 3,
        CYCLEWEAPONRIGHT   = 4,
        ZOOMIN             = 5,
        LOCKTARGET         = 6,
        ZOOMOUT            = 7,
        GROUPCONTROLFWD    = 8,
        GROUPCONTROLBWD    = 9,
        CONVERSATIONNO     = 10,
        CONVERSATIONYES    = 11,
        CHANGECAMERAVIEW   = 12,
        SNIPERZOOMIN       = 13,
        JUMP               = 14,
        ENTERVEHICLE       = 15,
        SPRINT             = 16,
        FIREWEAPON         = 17,
        CROUCH             = 18,
        LOOKBEHIND         = 19,
        ACTION             = 20,
        WALK               = 21,
    },
    INVEH = {
        STEERLEFT          = 0,  -- / STEERRIGHT (-128 / 128)
        STEERUP            = 1,  -- / STEERDOWN (-128 / 128)
        SPECIALCTRLLR      = 2,  -- (-128 / 128)
        SPECIALCTRLUD      = 3,  -- (-128 / 128)
        NEXTWEAPON         = 4,
        PREVWEAPON         = 5,
        HANDBRAKE          = 6,
        RADIOSTATIONUP     = 7,
        RADIOSTATIONDOWN   = 8,
        TOGGLESUBMISSION   = 9,
        LOOKLEFT           = 10,
        LOOKRIGHT          = 11,
        CHANGECAMERAVIEW   = 12,
        BRAKE              = 14,
        EXITVEHICLE        = 15,
        ACCELERATE         = 16, -- u starijim mapama se ponegdje navodi i 13
        FIREWEAPON         = 17,
        BIKEJUMP = 17,
        HORN               = 18,
        LOOKBEHIND         = 19,
    },
}
