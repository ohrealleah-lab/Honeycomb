-- WoW methods the addon uses that tests/fakewow.lua only pretends to have (they do
-- nothing in the tests). All are standard widget methods on both Forever and Retail.
-- A call not on this list stops the tests (W.checkCalls, review 2 #9): check that it
-- exists on both clients (and whether the fake should model it), then add it here.
return {
    SetValueStep = true,   -- Slider (Help's scroll bar)
    SetThumbTexture = true,   -- Slider (Help's scroll bar)
    SetScrollChild = true,   -- ScrollFrame (Help)
    SetOrientation = true,   -- Slider (Help's scroll bar)
    ClearFocus = true,
    HasScript = true,            -- only to check a model has OnModelLoaded (feature 14)
    EnableKeyboard = true,
    EnableMouseWheel = true,
    RegisterForClicks = true,
    RegisterForDrag = true,
    SetAllPoints = true,
    SetAutoFocus = true,
    SetClampedToScreen = true,
    SetClipsChildren = true,     -- the bouncing cards stay inside the window
    SetLooping = true,           -- the pulsing "You Win!"
    SetRotation = true,          -- confetti
    SetCamDistanceScale = true,  -- PlayerModel camera for wide creatures, only if the client has it
    SetDisplayInfo = true,       -- PlayerModel (feature 14 test)
    SetDuration = true,
    SetFontObject = true,
    SetFromAlpha = true,         -- Alpha animation (the badge glow's fade)
    SetToAlpha = true,
    SetHighlightTexture = true,
    SetHorizTile = true,         -- tiled background pictures (feature 16), only if the client has it
    SetID = true,
    SetJustifyH = true,
    SetKeepModelOnHide = true,   -- PlayerModel, only if the client has it
    SetMaxLetters = true,
    SetMovable = true,
    SetNormalTexture = true,
    SetOrder = true,
    SetPropagateKeyboardInput = true,
    SetPushedTexture = true,
    SetSmoothing = true,
    SetStartDelay = true,
    SetTexCoord = true,
    SetTextColor = true,
    SetToplevel = true,
    SetUserPlaced = true,
    SetVertTile = true,          -- tiled background pictures (feature 16), only if the client has it
    SetVertexColor = true,
    SetWordWrap = true,
    StartMoving = true,
    StopMovingOrSizing = true,
}
