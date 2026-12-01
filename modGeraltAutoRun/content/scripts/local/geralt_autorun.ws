// Geralt AutoRun 1.0.3. Script-only annotations, game 5.01.
// Only a camera-relative forward axis and a sprint request are supplied.
// Vanilla locomotion, CanSprint, stamina and speed calculations remain intact.

@addField(CPlayer)
private var garEnabled : bool;
@addField(CPlayer)
private var garKeyDown : bool;
@addField(CPlayer)
private var garWaitRelease : bool;
@addField(CPlayer)
private var garLastTick : float;
@addField(CPlayer)
private var garMode : name;
@addField(CPlayer)
private var garHorse : W3HorseComponent;
@addField(CPlayer)
private var garBoat : CBoatComponent;

@addMethod(CPlayer)
public function GARCancel()
{
    garEnabled = false;
    if (garHorse)
        garHorse.GARStop();
    if (garBoat)
        garBoat.GARStop();
    garHorse = NULL;
    garBoat = NULL;
    // A key held while leaving a menu must not arm the next gameplay context.
    garWaitRelease = true;
}

@addMethod(CPlayer)
public function GARCanRun() : bool
{
    var mode : name;
    var context : name;
    if (!thePlayer || !theGame || !theInput || this != thePlayer)
        return false;
    if (!((W3PlayerWitcher)this) || !thePlayer.GetInputHandler())
        return false;
    mode = thePlayer.GetCurrentStateName();
    context = theInput.GetContext();
    if (!((mode == 'Exploration' && context == 'Exploration' && !thePlayer.IsUsingVehicle())
        || (mode == 'HorseRiding' && context == 'Horse' && thePlayer.IsUsingHorse())
        || (mode == 'Sailing' && context == 'Boat')
        || (mode == 'Swimming' && GARIsSurfaceSwimming())))
        return false;
    if (!thePlayer.IsAlive() || thePlayer.IsInCombat())
        return false;
    if (!thePlayer.GetBIsInputAllowed() || !thePlayer.GetIsMovable() || thePlayer.IsUITakeInput())
        return false;
    if (theGame.IsPaused() || theGame.IsDialogOrCutscenePlaying()
        || theGame.IsCurrentlyPlayingNonGameplayScene() || theGame.IsBlackscreenOrFading())
        return false;
    if (!theGame.GetGuiManager() || theGame.GetGuiManager().IsAnyMenu())
        return false;
    if (theInput.IsInputIgnored('GARToggle') || theInput.IsVirtualKeyboardActive())
        return false;
    // This is the unmodified backward action, so S also cancels while W is held.
    if (AbsF(theInput.GetActionValue('MoveBackward')) > 0.01f)
        return false;
    if (mode != 'Exploration' && (theInput.GetActionValue('GI_AxisLeftY') < -0.01f
        || theInput.IsActionPressed('Decelerate') || theInput.IsActionPressed('GI_Decelerate')))
        return false;
    return true;
}

@addMethod(CPlayer)
public function GARIsSurfaceSwimming() : bool
{
    return thePlayer.GetCurrentStateName() == 'Swimming'
        && theInput.GetContext() == 'Swimming' && thePlayer.IsSwimming()
        && !thePlayer.IsDiving() && !thePlayer.IsUsingVehicle()
        && !theInput.IsActionPressed('DiveDown');
}

@addMethod(CPlayer)
public function GARUsesForwardSprint() : bool
{
    return thePlayer.GetCurrentStateName() == 'Exploration' || GARIsSurfaceSwimming();
}

@wrapMethod(CR4PlayerStateSwimming)
function ToggleDiving(toggle : bool)
{
    if (toggle)
        parent.GARCancel();
    wrappedMethod(toggle);
}

@wrapMethod(CR4PlayerStateSwimming)
function OnLeaveState(nextStateName : name)
{
    parent.GARCancel();
    wrappedMethod(nextStateName);
}

function GARJumpForwardAxis() : float
{
    if (thePlayer && thePlayer.GetCurrentStateName() == 'Exploration' && !thePlayer.IsUsingVehicle())
    {
        if (theInput.GetContext() == 'Exploration' && thePlayer.GARIsActive())
            return 1.0f;
        if (theInput.GetContext() == 'JumpClimb' && thePlayer.GARSuspendFootRun())
            return 1.0f;
    }
    return theInput.GetActionValue('GI_AxisLeftY');
}

@replaceMethod(CExplorationInput)
function UpdateDirectionVectors()
	{			
		var	l_InputMoveOnCameraV	: Vector;
		
		
		
		
		m_InputMoveOnPadV.X		= theInput.GetActionValue( 'GI_AxisLeftX' );
		m_InputMoveOnPadV.Y		= GARJumpForwardAxis();
		
		m_InputMoveOnPadV.Z		= 0.0f;
		m_InputMoveOnPadV.W		= 0.0f;
		
		
		m_InputModuleF			= VecLengthSquared( m_InputMoveOnPadV );
		if( m_InputModuleF < m_InputMinModuleF )
		{
			SetZeroInput();
			return;
		}
		
		
		m_InputModuleF				= SqrtF( m_InputModuleF );
		m_InputMoveOnPadNormalizedV	= m_InputMoveOnPadV / m_InputModuleF;
		
		
		if( m_InputModuleF > 1.0f )
		{
			m_InputModuleF		=	1.0f;
			m_InputMoveOnPadV	=	m_InputMoveOnPadNormalizedV;
		}
		
		
		l_InputMoveOnCameraV			= theCamera.GetCameraRight() 	* m_InputMoveOnPadV.X
										+ theCamera.GetCameraForward()	* m_InputMoveOnPadV.Y;
		m_InputMoveOnCameraNormalizedV	= VecNormalize( l_InputMoveOnCameraV );
		
		
		m_InputMoveOnPlaneV				=	l_InputMoveOnCameraV;
		m_InputMoveOnPlaneV.Z			=	0.0f;
		
		m_InputMoveOnPlaneNormalizedV	=	VecNormalize( m_InputMoveOnPlaneV );
		m_InputMoveOnPlaneV				=	m_InputModuleF * m_InputMoveOnPlaneNormalizedV;
	}

// Preserve an armed foot run only while vanilla temporarily owns the controls.
@addMethod(CPlayer)
public function GARSuspendFootRun() : bool
{
    var witcher : W3PlayerWitcher;
    var context : name;
    var substate : name;

    if (!garEnabled || garMode != 'Exploration' || !thePlayer || this != thePlayer
        || !theInput || !theGame || GetCurrentStateName() != 'Exploration' || IsUsingVehicle())
        return false;
    context = theInput.GetContext();
    if (context != 'RadialMenu' && context != 'JumpClimb')
        return false;
    witcher = (W3PlayerWitcher)this;
    if (!witcher || !GetInputHandler() || !IsAlive() || IsInCombat()
        || !GetBIsInputAllowed() || !GetIsMovable() || theInput.IsVirtualKeyboardActive()
        || theGame.IsDialogOrCutscenePlaying() || theGame.IsCurrentlyPlayingNonGameplayScene()
        || theGame.IsBlackscreenOrFading() || !theGame.GetGuiManager() || theGame.GetGuiManager().IsAnyMenu()
        || (theGame.IsPaused() && (context != 'RadialMenu' || !theGame.IsPausedForReason("FastMenu"))))
        return false;
    if (context == 'RadialMenu')
    {
        if (witcher.GetRadialPopupShown())
            return false;
    }
    else
    {
        if (!witcher.substateManager || IsUITakeInput()
            || AbsF(theInput.GetActionValue('MoveBackward')) > 0.01f
            || theInput.GetActionValue('GI_AxisLeftY') < -0.01f)
            return false;
        substate = witcher.substateManager.GetStateCur();
        if (substate != 'Jump' && substate != 'IdleJump' && substate != 'Land' && substate != 'StartFalling' && substate != 'Roll')
            return false;
    }
    garWaitRelease = true;
    garLastTick = theGame.GetEngineTimeAsSeconds();
    return true;
}

@addMethod(CPlayer)
public function GARIsActive() : bool
{
    if (!garEnabled || GARSuspendFootRun())
        return false;
    if (!GARCanRun() || garMode != thePlayer.GetCurrentStateName()
        || theGame.GetEngineTimeAsSeconds() - garLastTick > 0.75f)
    {
        GARCancel();
        return false;
    }
    return true;
}

@addMethod(CPlayer)
public function GARUpdate()
{
    var down : bool;
    var now : float;

    down = theInput.GetActionValue('GARToggle') > 0.7f;
    now = theGame.GetEngineTimeAsSeconds();
    if (GARSuspendFootRun())
        return;
    if (!GARCanRun())
    {
        GARCancel();
        garKeyDown = down;
        garLastTick = now;
        return;
    }
    // Also fail closed after a pause/tick gap even if native UI skipped a hook.
    if (garEnabled && (now - garLastTick > 0.75f || garMode != thePlayer.GetCurrentStateName()))
        GARCancel();
    garLastTick = now;
    if (garWaitRelease)
    {
        if (!down)
            garWaitRelease = false;
        garKeyDown = down;
        return;
    }
    if (down && !garKeyDown)
    {
        if (garEnabled)
            GARCancel();
        else
        {
            garMode = thePlayer.GetCurrentStateName();
            garEnabled = true;
        }
    }
    garKeyDown = down;
}

@wrapMethod(CPlayer)
function OnSpawned(spawnData : SEntitySpawnData)
{
    // None of the GAR fields is saved; reset explicitly on every spawn/load too.
    garEnabled = false;
    garKeyDown = false;
    garWaitRelease = true;
    garLastTick = 0.0f;
    wrappedMethod(spawnData);
}

@wrapMethod(CR4Player)
function OnPlayerTickTimer(deltaTime : float)
{
    GARUpdate();
    wrappedMethod(deltaTime);
}

// Observe the stable outer timer, including states other than Sailing.
// The switch is unchanged; the mounted driver explicitly pumps the boat input.
@wrapMethod(CPlayer)
function PlayerTick(deltaTime : float, id : int)
{
    var boat : W3Boat;
    var component : CBoatComponent;
    wrappedMethod(deltaTime, id);
    if (this == thePlayer && (thePlayer.IsOnBoat() || theInput.GetContext() == 'Boat'))
    {
        boat = (W3Boat)thePlayer.GetUsedVehicle();
        if (boat)
        {
            component = boat.GetBoatComponent();
            if (component)
                component.GARPumpInput();
        }
        GARBoatDiagnosticTick();
    }
    else if (garBoatDiagNotices > 0)
        GARHideBoatDiagnostics();
}

// UseGenericVehicle overrides this event without forwarding to CR4Player.
// HorseRiding and Sailing inherit that override, so they need this entry point.
@wrapMethod(CR4PlayerStateUseGenericVehicle)
function OnPlayerTickTimer(deltaTime : float)
{
    parent.GARUpdate();
    wrappedMethod(deltaTime);
}

@wrapMethod(CR4PlayerStateUseGenericVehicle)
function OnLeaveState(nextStateName : name)
{
    parent.GARCancel();
    parent.GARHideBoatDiagnostics();
    wrappedMethod(nextStateName);
}



@wrapMethod(CPlayer)
function GetIsSprintToggled() : bool
{
    var original : bool;
    original = wrappedMethod();
    // Effective request only: do not overwrite the user's actual sprint toggle.
    return (GARIsActive() && GARUsesForwardSprint()) || original;
}

@wrapMethod(CPlayer)
function IsSprintActionPressed() : bool
{
    var original : bool;
    original = wrappedMethod();
    return (GARIsActive() && GARUsesForwardSprint()) || original;
}





@wrapMethod(CPlayer)
function SetUITakeInput(val : bool)
{
    if (val && !GARSuspendFootRun())
        GARCancel();
    wrappedMethod(val);
}

@wrapMethod(CR4HudModuleRadialMenu)
function HideRadialMenu()
{
    // The HUD may have paused or slowed player ticks while the wheel was open.
    if (thePlayer)
        thePlayer.GARSuspendFootRun();
    wrappedMethod();
}

@wrapMethod(CR4MenuBase)
function OnMenuShown()
{
    if (thePlayer)
        thePlayer.GARCancel();
    wrappedMethod();
}

// Read the physical axis normally. No native function is wrapped or replaced.
function GARGetForwardAxis() : float
{
    var value : float;
    value = theInput.GetActionValue('GI_AxisLeftY');
    if (thePlayer)
    {
        if (value < -0.01f && theInput.GetContext() != 'RadialMenu')
            thePlayer.GARCancel();
        if (thePlayer.GARIsActive() && thePlayer.GARUsesForwardSprint())
            return 1.0f;
    }
    return value;
}

// Vanilla also constructs SInputAction values in HAX_SignToThrowItemRestore.
// These are local game actions, never keyboard events sent to Windows.
function GARInputAction(pressed : bool, previous : bool) : SInputAction
{
    var action : SInputAction;
    if (pressed)
        action.value = 1.0f;
    if (previous)
        action.lastFrameValue = 1.0f;
    return action;
}

// Preserve the real input action's name, pattern and other native metadata.
function GARBoatAction(action : SInputAction, value : float, previous : float) : SInputAction
{
    action.value = value;
    action.lastFrameValue = previous;
    return action;
}

// Temporary diagnostic candidate: bounded trace and the existing debug HUD.
// No extender/file logger is required. LogChannel is optional in debug builds.
@addField(CPlayer)
private var garBoatDiagNotices : int;
@addField(CPlayer)
private var garBoatDiagKeyHits : int;
@addField(CPlayer)
private var garBoatDiagKeyDown : bool;
@addField(CPlayer)
private var garBoatDiagEnabled : bool;
@addField(CPlayer)
private var garBoatDiagLines : array<string>;
@addField(CPlayer)
private var garBoatGatherCount : int;
@addField(CPlayer)
private var garBoatDiagEvents : int;
@addField(CPlayer)
private var garBoatLastGear : int;
@addField(CPlayer)
private var garBoatLastRaw : string;
@addField(CPlayer)
private var garBoatLastActive : bool;
@addField(CPlayer)
private var garBoatLastDisplay : float;

@addMethod(CPlayer)
public function GARBoatDiagnosticsEnabled() : bool
{
    return garBoatDiagEnabled;
}

@addMethod(CPlayer)
public function GARBoatDiagnosticRecord(text : string)
{
    if (!garBoatDiagEnabled || garBoatDiagEvents >= 64)
        return;
    garBoatDiagEvents += 1;
    garBoatDiagLines.PushBack(text);
    if (garBoatDiagLines.Size() > 6)
        garBoatDiagLines.Erase(0);
    LogChannel('AutoRun', text);
}

@addMethod(CPlayer)
public function GARBoatGatherTrace(gear : int, raw : string, active : bool) : bool
{
    var changed : bool;
    garBoatGatherCount += 1;
    changed = garBoatGatherCount == 1 || gear != garBoatLastGear
        || raw != garBoatLastRaw || active != garBoatLastActive;
    garBoatLastGear = gear;
    garBoatLastRaw = raw;
    garBoatLastActive = active;
    if (changed)
        GARBoatDiagnosticRecord("gather=" + garBoatGatherCount + " auto=" + active + " gear=" + gear + " " + raw);
    return changed && garBoatDiagEvents < 64;
}

@addMethod(CPlayer)
public function GARHideBoatDiagnostics()
{
    garBoatGatherCount = 0;
    garBoatDiagEvents = 0;
    garBoatDiagLines.Clear();
    garBoatLastDisplay = 0.0f;
    garBoatDiagNotices = 0;
    garBoatDiagKeyHits = 0;
    garBoatDiagKeyDown = false;
}

@addMethod(CPlayer)
public function GARBoatDiagnosticTick()
{
    var text : string;
    var i : int;
    var down : bool;
    var boat : W3Boat;
    var component : CBoatComponent;
    if (!garBoatDiagEnabled)
        return;
    down = theInput.GetActionValue('GARToggle') > 0.7f;
    if (down && !garBoatDiagKeyDown)
        garBoatDiagKeyHits += 1;
    garBoatDiagKeyDown = down;
    if (garBoatDiagNotices >= 12 || theGame.GetEngineTimeAsSeconds() - garBoatLastDisplay < 5.0f)
        return;
    garBoatLastDisplay = theGame.GetEngineTimeAsSeconds();
    garBoatDiagNotices += 1;
    text = "AutoRUN 0.2.7 DIAG state=" + NameToString(thePlayer.GetCurrentStateName())
        + " ctx=" + NameToString(theInput.GetContext()) + " keyHits=" + garBoatDiagKeyHits
        + " allowed=" + GARCanRun() + " active=" + garEnabled + " gather=" + garBoatGatherCount
        + " route=" + theGame.GARBoatRouteIsEnabled();
    boat = (W3Boat)thePlayer.GetUsedVehicle();
    if (boat)
    {
        component = boat.GetBoatComponent();
        if (component)
            text += " | boat driver=" + (component.user == thePlayer) + " gear=" + component.GetCurrentGear()
                + " speed=" + component.GetLinearVelocityXY();
    }
    text += " | input=" + thePlayer.GetBIsInputAllowed() + " movable=" + thePlayer.GetIsMovable()
        + " UI=" + thePlayer.IsUITakeInput() + " ignored=" + theInput.IsInputIgnored('GARToggle')
        + " raw A=" + theInput.GetActionValue('GI_Accelerate') + " D=" + theInput.GetActionValue('GI_Decelerate');
    i = Max(0, garBoatDiagLines.Size() - 2);
    while (i < garBoatDiagLines.Size())
    {
        text += " | " + garBoatDiagLines[i];
        i += 1;
    }
    // Ordinary gameplay notification, independent of hidden DebugTextModule.
    theGame.GetGuiManager().ShowNotification(text, 6000.0f, false);
}

@addMethod(CPlayer)
public function GARSetBoatDiagnostics(enabled : bool)
{
    garBoatDiagEnabled = enabled;
    GARHideBoatDiagnostics();
}

exec function garboatdiag(enabled : bool)
{
    if (thePlayer)
        thePlayer.GARSetBoatDiagnostics(enabled);
}

function GARHorseForwardAxis(horse : W3HorseComponent) : float
{
    if (horse.lastRider == thePlayer && thePlayer.GARIsActive()
        && thePlayer.GetCurrentStateName() == 'HorseRiding')
        return 1.0f;
    return theInput.GetActionValue('GI_AxisLeftY');
}

@addMethod(CPlayer)
public function GARTrackHorse(horse : W3HorseComponent)
{
    garHorse = horse;
}

@addMethod(CPlayer)
public function GARTrackBoat(boat : CBoatComponent)
{
    garBoat = boat;
}

@addField(W3HorseComponentStateExploration)
private var garHorseInput : bool;

@addMethod(W3HorseComponentStateExploration)
public function GARStop()
{
    if (garHorseInput)
    {
        garHorseInput = false;
        if (parent.lastRider == thePlayer)
        {
            // Do not release a lock now being held by the player's Shift.
            if (!theInput.IsActionPressed('Canter') && !theInput.IsActionPressed('Gallop'))
            {
                OnSpeedHold(GARInputAction(false, true));
                if (theInput.GetActionValue('GI_AxisLeftY') <= 0.01f)
                    OnHorseStop();
            }
        }
    }
}

@addMethod(W3HorseComponent)
public function GARStop()
{
    if (GetCurrentStateName() == 'Exploration')
        ((W3HorseComponentStateExploration)GetState('Exploration')).GARStop();
}

@wrapMethod(W3HorseComponentStateExploration)
function ProcessControlInput(lr : float, fb : float, timeDelta : float, useLocalSpace : bool)
{
    if (parent.lastRider == thePlayer && thePlayer.GARIsActive()
        && (AbsF(theInput.GetActionValue('GI_AxisLeftY')) > 0.01f
            || theInput.IsActionPressed('Canter') || theInput.IsActionPressed('Gallop')
            || theInput.IsActionPressed('Stop')))
        thePlayer.GARCancel();
    if (parent.lastRider == thePlayer && thePlayer.GARIsActive()
        && thePlayer.GetCurrentStateName() == 'HorseRiding'
        && IsHorseControllable() && !dismountRequest)
    {
        thePlayer.GARTrackHorse(parent);
        if (!garHorseInput && currSpeed > MIN_SPEED)
        {
            garHorseInput = true;
            // Fallback gait when the faster gait is disallowed.
            OnSpeedHold(GARInputAction(true, false));
        }
        // Same gait request as the vanilla double-tap branch, not a key sequence.
        // UpdateLogic still applies the original stamina drain and cooldown clamp.
        if (currSpeed > MIN_SPEED && OnCanGallop() && !IsSpeedLocked('OnGallop') && !staminaBreak
            && !isStopping && !isReversing
            && ((CActor)parent.GetEntity()).GetStat(BCS_Stamina) > 0.1f)
        {
            if (destSpeed != CANTER_SPEED)
            {
                destSpeed = CANTER_SPEED;
                // The requested gait is sufficient; avoid a second spur event.
            }
            ToggleSpeedLock('OnGallop', true);
        }
        fb = 1.0f;
    }
    else
        GARStop();
    wrappedMethod(lr, fb, timeDelta, useLocalSpace);
}

@addField(CBoatComponent)
private var garBoatInput : bool;
@addField(CBoatComponent)
private var garBoatBrake : bool;

// The stock native update chooses this route before consuming boat input.
// Preserve the exact prior value and restore it when the temporary lease ends.
@addField(CR4Game)
private var garBoatRouteOwned : bool;
@addField(CR4Game)
private var garBoatRoutePrevious : string;

@addMethod(CR4Game)
public function GARBoatRouteIsEnabled() : bool
{
    var value : string;
    // GetGameplayConfigBoolValue reads a different reflected gameplay object.
    // This variable belongs to the native raw-config registry instead.
    value = StrLower(GetInGameConfigWrapper().GetRawConfigValueByStr("Gameplay/BoatCamera", "BoatLocalSpaceCamera"));
    return value == "true" || value == "1";
}

@addMethod(CR4Game)
public function GARAcquireBoatRoute() : bool
{
    if (GARBoatRouteIsEnabled())
        return true;
    if (!garBoatRouteOwned)
    {
        garBoatRoutePrevious = GetInGameConfigWrapper().GetRawConfigValueByStr("Gameplay/BoatCamera", "BoatLocalSpaceCamera");
        if (garBoatRoutePrevious == "")
            garBoatRoutePrevious = "false";
        garBoatRouteOwned = true;
    }
    GetInGameConfigWrapper().SetRawConfigValueByStr("Gameplay/BoatCamera", "BoatLocalSpaceCamera", "true");
    return GARBoatRouteIsEnabled();
}

@addMethod(CR4Game)
public function GARReleaseBoatRoute()
{
    if (garBoatRouteOwned)
    {
        GetInGameConfigWrapper().SetRawConfigValueByStr("Gameplay/BoatCamera", "BoatLocalSpaceCamera", garBoatRoutePrevious);
        garBoatRouteOwned = false;
    }
}

@wrapMethod(CR4Game)
function OnGameEnded()
{
    GARReleaseBoatRoute();
    wrappedMethod();
}

@wrapMethod(CBoatComponent)
function OnDismountStarted(entity : CEntity)
{
    if (entity == thePlayer)
    {
        thePlayer.GARCancel();
        garBoatInput = false;
        garBoatBrake = false;
        theGame.GARReleaseBoatRoute();
    }
    wrappedMethod(entity);
}

// Select the stock script-input branch. The engine itself calls the gather
// event at the correct point; a timer-side SetInputValues is overwritten.
@addMethod(CBoatComponent)
public function GARPumpInput()
{
    var manual : bool;
    if (user != thePlayer || !mountAnimationFinished)
    {
        theGame.GARReleaseBoatRoute();
        return;
    }
    manual = AbsF(theInput.GetActionValue('GI_AxisLeftY')) > 0.01f
        || theInput.IsActionPressed('GI_Accelerate') || theInput.IsActionPressed('GI_Decelerate');
    if (manual)
    {
        // Leave physical actions entirely to the engine, avoiding double presses.
        if (thePlayer.GARIsActive())
            thePlayer.GARCancel();
        garBoatInput = false;
        garBoatBrake = false;
        theGame.GARReleaseBoatRoute();
        return;
    }
    if (thePlayer.GARIsActive() || garBoatInput || garBoatBrake)
    {
        if (!theGame.GARAcquireBoatRoute())
        {
            thePlayer.GARCancel();
            garBoatInput = false;
            garBoatBrake = false;
            theGame.GARReleaseBoatRoute();
            thePlayer.GARBoatDiagnosticRecord("ERROR: stock boat script-input route was not enabled");
        }
    }
    else
        theGame.GARReleaseBoatRoute();
}

@addMethod(CBoatComponent)
public function GARStop()
{
    if (garBoatInput)
    {
        garBoatInput = false;
        garBoatBrake = true;
    }
}

// The boat hands SInputAction values directly to its native control routine.
// Keep that routine and the camera/rudder calculations unchanged.
@replaceMethod(CBoatComponent)
function OnGatherBoatInput()
{
    var accelerate : SInputAction;
    var decelerate : SInputAction;
    var stickTilt : Vector;
    var active : bool;
    var manual : bool;
    var beforeGear : int;
    var trace : bool;
    var raw : string;

    accelerate = theInput.GetAction('GI_Accelerate');
    decelerate = theInput.GetAction('GI_Decelerate');
    stickTilt.X = theInput.GetActionValue('GI_AxisLeftX');
    stickTilt.Y = theInput.GetActionValue('GI_AxisLeftY');
    beforeGear = GetCurrentGear();
    manual = AbsF(stickTilt.Y) > 0.01f || accelerate.value > 0.01f || decelerate.value > 0.01f;
    if (user == thePlayer && manual)
    {
        // Physical throttle/brake wins immediately; no automatic braking over it.
        if (thePlayer.GARIsActive())
            thePlayer.GARCancel();
        garBoatInput = false;
        garBoatBrake = false;
    }
    active = user == thePlayer && thePlayer.GARIsActive()
        && thePlayer.GetCurrentStateName() == 'Sailing' && !manual;
    if (user == thePlayer && thePlayer.GARBoatDiagnosticsEnabled())
    {
        raw = "raw A=" + NameToString(accelerate.aName) + ":" + accelerate.value + "/" + accelerate.lastFrameValue
            + " D=" + NameToString(decelerate.aName) + ":" + decelerate.value + "/" + decelerate.lastFrameValue
            + " pat=" + NameToString(accelerate.patternName) + "/" + accelerate.isActivatedWithPattern;
        trace = thePlayer.GARBoatGatherTrace(beforeGear, raw, active);
    }
    if (active)
    {
        thePlayer.GARTrackBoat(this);
        if (garBoatInput)
            accelerate = GARBoatAction(accelerate, 1.0f, 1.0f);
        else
            accelerate = GARBoatAction(accelerate, 1.0f, 0.0f);
        stickTilt.Y = 1.0f;
        garBoatInput = true;
        garBoatBrake = false;
    }
    else
    {
        GARStop();
        if (garBoatBrake)
        {
            // Shift release and normal brake presses until neutral, never reverse.
            accelerate = GARBoatAction(accelerate, 0.0f, 1.0f);
            if (user == thePlayer && GetCurrentGear() > 0)
            {
                decelerate = GARBoatAction(decelerate, 1.0f, 0.0f);
                stickTilt.Y = 0.0f;
            }
            else
            {
                garBoatBrake = false;
                decelerate = GARBoatAction(decelerate, 0.0f, 1.0f);
            }
        }
    }
    SetInputValues(accelerate, decelerate, stickTilt, localSpaceCameraTurnPercent);
    if (trace)
        thePlayer.GARBoatDiagnosticRecord("sent A=" + NameToString(accelerate.aName) + ":" + accelerate.value + "/" + accelerate.lastFrameValue
            + " D=" + decelerate.value + "/" + decelerate.lastFrameValue + " Y=" + stickTilt.Y
            + " gear=" + beforeGear + "->" + GetCurrentGear() + " speed=" + GetLinearVelocityXY());
}

@wrapMethod(CR4MenuBase)
function OnConfigUI()
{
    if (thePlayer)
        thePlayer.GARCancel();
    wrappedMethod();
}

@wrapMethod(CPlayerInput)
function OnIngameMenu(action : SInputAction)
{
    if (thePlayer && (IsPressed(action) || IsReleased(action)))
        thePlayer.GARCancel();
    wrappedMethod(action);
}

@wrapMethod(CPlayer)
function SetManualControl(movement : bool, camera : bool)
{
    if (!movement)
        GARCancel();
    wrappedMethod(movement, camera);
}

// CD PROJEKT S.A. original method calculations; only forward-axis read changes.
@replaceMethod(CPlayer)
function HandleMovement( deltaTime : float )
	{
		var leftStickVector 	: Vector;
		var rightStickVector 	: Vector; 
	
		var rawLengthL 	: float;
		var rawLengthR	: float;
	
		var len : float;
		var i : int;	
	
		prevRawLeftJoyVec = rawLeftJoyVec;
		prevRawRightJoyVec = rawRightJoyVec;

		rawLeftJoyVec.X = theInput.GetActionValue( 'GI_AxisLeftX' ); 
		rawLeftJoyVec.Y = GARGetForwardAxis();

		if ( thePlayer.IsPCModeEnabled() )
		{
			rawRightJoyVec.X = theInput.GetActionValue( 'GI_MouseDampX' ); 
			rawRightJoyVec.Y = theInput.GetActionValue( 'GI_MouseDampY' ); 			
		}
		else
		{
			rawRightJoyVec.X = theInput.GetActionValue( 'GI_AxisRightX' ); 
			rawRightJoyVec.Y = theInput.GetActionValue( 'GI_AxisRightY' ); 
		}
			
		leftStickVector = rawLeftJoyVec;
		rightStickVector = rawRightJoyVec;
		
		
		if ( VecDot2D( prevRawLeftJoyVec, leftStickVector ) < 0.0f )
		{
			leftStickVector = lastValidLeftJoyVec;
		}
		else
		{
			lastValidLeftJoyVec = leftStickVector;
		}
		if ( VecDot2D( prevRawRightJoyVec, rightStickVector ) < 0.0f )
		{
			rightStickVector = lastValidRightJoyVec;
		}
		else
		{
			lastValidRightJoyVec = rightStickVector;
		}
		
		rawLengthL = VecLength( leftStickVector );
		rawLengthR = VecLength( rightStickVector );
		SetBehaviorVariable( 'lAxisLength', ClampF( rawLengthL, 0.0f, 1.0f ) );
		
		
		rawLeftJoyRot = VecHeading( leftStickVector );
		rawRightJoyRot = VecHeading( rightStickVector );
		
		if( rawLengthL > 0 )
		{
			bLAxisReleased = false;
			if( isSprinting )
			{
				if ( rawLengthL > 0.6 )
				{
					rawPlayerSpeed = 1.3;
					allowStopRunCheck = true;
					RemoveTimer( 'StopRunDelayedInputCheck' );
				}
				else
				{
					if ( allowStopRunCheck )
					{
						allowStopRunCheck = false;
						AddTimer( 'StopRunDelayedInputCheck', 0.25f, false );
					}
				}
			}
			else
			{
				if ( this.GetCurrentStateName() == 'Exploration' )
				{
					rawPlayerSpeed = 0.9*rawLengthL;
				}
				else
				{
					if ( rawLengthL > 0.6 )
					{
						rawPlayerSpeed = 0.8;
					}
					else
					{
						rawPlayerSpeed = 0.4;
					}
				}
			}
		}
		else
		{
			if ( isSprinting )
			{
				if  ( allowStopRunCheck )
				{
					allowStopRunCheck = false;
					AddTimer( 'StopRunDelayedInputCheck', 0.25f, false );
				}
			}
			else
			{	
				rawPlayerSpeed = 0.f;
			}
			bLAxisReleased = true;
		}
		
		if ( rawLengthR > 0 )
			bRAxisReleased = false;
		else
			bRAxisReleased = true;
		
		ProcessLAxisCaching();
		
		SetBehaviorVariable( 'moveSpeedWhileCasting', rawPlayerSpeed );

		if ( rawPlayerSpeed > 0.f )
		{
			rawPlayerHeading = AngleDistance( theCamera.GetCameraHeading(), -rawLeftJoyRot );
			if ( rawPlayerSpeed > 0.1f )
			{
				cachedRawPlayerHeading = rawPlayerHeading; 
				
			}
			if ( IsInCombatAction() )
			{
				canResetCachedCombatActionHeading = false;
				cachedCombatActionHeading = cachedRawPlayerHeading;
			}
		}

		
		rawPlayerAngle = AngleDistance( rawPlayerHeading, GetHeading() );

		if ( !ProcessLockTargetSelectionInput( rightStickVector, rawLengthR ) )
			ProcessLockTargetSelectionInput( rightStickVector, rawLengthR );
	}

// CD PROJEKT S.A. original method calculations; only forward-axis read changes.
@replaceMethod(CR4Player)
function WouldLikeToMove() : bool
	{
		var speedVec : Vector;
		var speed, speedMult : float;

		
		speedVec.X = theInput.GetActionValue( 'GI_AxisLeftX' ); 
		speedVec.Y = GARGetForwardAxis();
		speed = VecLength2D( speedVec );
		
		return speed > 0.1f;
	}

// CD PROJEKT S.A. original method calculations; only forward-axis read changes.
@replaceMethod(CR4LocomotionPlayerControllerScript)
function CalculateInputVector() : Vector
	{
		var vec : Vector;
		
		vec.X = theInput.GetActionValue( 'GI_AxisLeftX' );
		vec.Y = GARGetForwardAxis();
		
		return vec;
	}

// CD PROJEKT S.A. original method calculations; only forward-axis read changes.
@replaceMethod(CR4LocomotionPlayerControllerScript)
function GetInputHeading() : float
	{
		var inputVector	: Vector;
		
		inputVector.X = theInput.GetActionValue( 'GI_AxisLeftX' );
		inputVector.Y = GARGetForwardAxis();
		
		return AngleNormalize( VecHeading( inputVector ) );
	}

// CD PROJEKT S.A. original method calculations; only forward-axis read changes.
@replaceMethod(CR4LocomotionPlayerControllerScript)
function GetInputInPlayerSpace( playerHeadingInCamSpace : float, out anyInput : bool ) : Vector
	{
		var inputVector			: Vector;
		var	relativeDirection	: Vector;
		var direction			: float;
		var inputHeading		: float;
		
		inputVector.X	= theInput.GetActionValue( 'GI_AxisLeftX' );
		inputVector.Y	= GARGetForwardAxis();
		
		anyInput		= inputVector.X != 0.0f || inputVector.Y != 0.0f; 
		
		
		if( anyInput )
		{
			inputHeading		= AngleNormalize( VecHeading(inputVector) );		
			direction			= playerHeadingInCamSpace - inputHeading;
			relativeDirection	= VecFromHeading( -direction + player.GetHeading() );
		}
		else
		{
			relativeDirection	= VecFromHeading( player.GetHeading() );
		}
		
		return relativeDirection;
	}

// CD PROJEKT S.A. original method calculations; only forward-axis read changes.
@replaceMethod(CR4LocomotionPlayerControllerScript)
function CalculateInputAngularSpeed() : float
	{
		var inputVec : Vector;		
		var angSpeed : float;
		var inputHeading, previousInputHeading : float;
		
		inputVec.X = theInput.GetActionValue( 'GI_AxisLeftX' );
		inputVec.Y = GARGetForwardAxis();
		
		inputVec = VecNormalize2D(inputVec);
		
		inputHeading = VecHeading(inputVec);
		previousInputHeading = VecHeading(previousInputVector);
		
		if( inputHeading < 0.0f )
		{
			inputHeading += 360;
		}
		
		if ( previousInputHeading < 0.0f )
		{
			previousInputHeading += 360;
		}
		
		angSpeed = inputHeading - previousInputHeading;
		
		if ( angSpeed > 180 )
		{
			angSpeed = - ( 360 - angSpeed );
		}
	 
		if ( angSpeed < - 180 )
		{
			angSpeed = 360 + angSpeed;
		}
		
		angSpeed = AbsF(angSpeed);
	
		
		
		
		
		
		
			
			previousInputVector = inputVec;
		
		
		return angSpeed;
	}


// Original CDPR calculations; only the controlled horse forward-axis read changes.
@replaceMethod(W3HorseComponentStateExploration)
function UpdateLogic( dt : float )
	{
		var actorParent : CActor;
		var player : W3PlayerWitcher;
		var slidingDisablesControll : bool;
		
		
		var waterDepth : float;
		var lookatPos : Vector;

		var staminaBreakSpeed : float;
		var displacementToleranceFactor : float;
		var outPosition : Vector;
		var outNormal : Vector;
		var collisionGroupsNames 			: array<name>;
		var speedFactor : float;
		var forwardDisplacement : float;
		var dbgSphereName : array<name>;

		if (currSpeed == CANTER_SPEED)
		{
			speedFactor = 10.0;
		}
		else
		{
			speedFactor = 5.0;
		}
		
		if(!thePlayer.GetIsHorseRacing())
			parentActor.SetBehaviorVariable( 'isRearingEnabled', 1.0 );
		else
			parentActor.SetBehaviorVariable( 'isRearingEnabled', 0.0 );
			
		waterDepth = GetSubmergeDepth();
		parentActor.SetBehaviorVariable( 'submergeDepth', ClampF( waterDepth, -5.0, 5.0 ) );
		
		if(waterDepth < -0.6f)
		{
			lookatPos = parentActor.GetWorldPosition() + VecConeRand(parentActor.GetHeading(), 0, 5,5) + Vector(0,0,2);
			
			parentActor.SetBehaviorVectorVariable( 'lookAtTarget', lookatPos );
			parentActor.SetBehaviorVariable( 'headWaterDepth', ClampF(-waterDepth/1.5, 0, 1) );
			parentActor.SetBehaviorVariable( 'lookatOn', 1.0f );
		}
		else
		{
			parentActor.SetBehaviorVariable( 'headWaterDepth', 0.f );
		}
		
		
		
		if( waterDepth < -2.f || CheckSliding( slidingDisablesControll ) )
			OnHideHorse();
			
		if( roadFollowBlock > 0.0 )
		{
			roadFollowBlock -= dt;
			if( roadFollowBlock < 0.0 )
				roadFollowBlock = 0.0;
		}
		
		useSimpleStaminaManagement = parent.ShouldUseSimpleStaminaManagement();
		
		if( thePlayer.GetIsMovable() && IsHorseControllable() && !dismountRequest && !slidingDisablesControll )
		{
			if (theGame.GetInGameConfigWrapper().GetVarValue('NewHorseControls', 'UseNewControls') == "true")
			{
				rl = theInput.GetActionValue( 'GI_AxisLeftX' ) * StringToFloat(theGame.GetInGameConfigWrapper().GetVarValue('Controls', 'SteeringSensitivity'));
			}
			else
			{
				rl = theInput.GetActionValue( 'GI_AxisLeftX' );
			}
			fb = GARHorseForwardAxis(parent);
		}
		else
		{
			rl = 0.0;
			fb = 0.0;
		}

		
		
		
		
		
		isReversing	= false;
		if(currSpeed == MIN_SPEED && fb < 0.f && parent.lastRider == thePlayer )
		{
			isReversing	= true;
		}	
		
		
		
		SetTimeoutForCurrentSpeed();
		MaintainCameraVariables( dt );
		
		
		if( ( !useSimpleStaminaManagement && destSpeed > GALLOP_SPEED ) || ( !IsSpeedLocked() && destSpeed > MIN_SPEED && !rl && !fb ) || ( !IsSpeedLocked() && destSpeed > TROT_SPEED ) )
		{
			if( maintainSpeedTimer > speedTimeoutValue )
			{
				destSpeed = MaxF( MIN_SPEED, destSpeed - 1.f );
				maintainSpeedTimer = 0.0;
			}
			else
			{
				maintainSpeedTimer += dt;
			}
		}
		
		actorParent = (CActor)parent.GetEntity();
		
		if ( useSimpleStaminaManagement && currSpeed >= GetMinimumSpeedForStaminaDrain() && !isFollowingRoad )
		{
			
			if(thePlayer.GetIsHorseRacing())
				actorParent.DrainStamina( ESAT_FixedValue, 3.33f*dt, 1.f, '', 0.f, 1.f );
			else
				actorParent.DrainStamina( ESAT_FixedValue, 3.33f*dt, 1.f, '', 0.f, 0.45f );
			
			if ( actorParent.GetStat( BCS_Stamina ) <= 0.f )
			{
				staminaBreak = true;
				staminaCooldownTimer = 0.f;
				theGame.HapticStart( "classic_vibro_small_oneshot" );
			}
		}
		
		destSpeed = MinF( destSpeed, speedRestriction );
		destSpeed = MinF( destSpeed, speedRestriction2 );
		
		if( currSpeed > destSpeed && currSpeed < GALLOP_SPEED )
			PlayVoicesetSlowerHorse();
		
		if ( IsMountsRemasterEnabled() )
		{
			ProcessControlInput( rl, fb, dt, parent.IsControllableInLocalSpace() );
		}
		else
		{
			ProcessControlInput( rl, fb, dt, parent.IsControllableInLocalSpace() || parent.riderSharedParams.mountStatus == VMS_mountInProgress );
		}
		
		((CActor)parent.GetEntity()).SetShouldFilterObstacles( 
			theGame.GetInGameConfigWrapper().GetVarValue('NewHorseControls', 'UseNewControls') == "true" && theGame.GetInGameConfigWrapper().GetVarValue('NewHorseControls', 'TreeFiltering') == "true");

		
		

		if (!PerformAutoJumpTest2(rl, fb))
		{
			thePlayer.GetVisualDebug().AddText( 'AutoJumpTest2', "PerformAutoJumpTest2 (space behind)", thePlayer.GetWorldPosition() + Vector( 0.f,0.f,2.7f ), true, , Color( 255, 0, 0 ) );
		}
		else
		{
			thePlayer.GetVisualDebug().AddText( 'AutoJumpTest2', "PerformAutoJumpTest2 (space behind)" , thePlayer.GetWorldPosition() + Vector( 0.f,0.f,2.7f ), true, , Color( 0, 255, 0 ) );
		}

		
		
		
		
		
		
		
		

		
		
		
		
		
		
		
		

		currentUpdatePosition = parentActor.GetWorldPosition();
		thePlayer.GetVisualDebug().AddText( 'AutoJumpForwardDisplacement', "Forward displacement: " + FloatToString(CalculateForwardDisplacement(currentUpdatePosition, previousUpdatePosition, parentActor.GetHeadingVector())), thePlayer.GetWorldPosition() + Vector( 0.f,0.f,2.4f ), true, , Color( 0, 0, 255 ) );		
		
		thePlayer.GetVisualDebug().AddText( 'AutoJumpSpeed', "Delta time scaled speed: " +  FloatToString(dt * currSpeed), thePlayer.GetWorldPosition() + Vector( 0.f,0.f,2.3f ), true, , Color( 0, 0, 255 ) );		
		

		collisionGroupsNames.PushBack('Static');
		collisionGroupsNames.PushBack('Terrain');
		collisionGroupsNames.PushBack('Destructible');

		forwardDisplacement = CalculateForwardDisplacement(currentUpdatePosition, previousUpdatePosition, parentActor.GetHeadingVector());

		if (destSpeed < GALLOP_SPEED)
		{
			accumulatedForwardDisplacement = 0.f;
		}
		else
		{
			accumulatedForwardDisplacement = accumulatedForwardDisplacement + forwardDisplacement;
		}
		thePlayer.GetVisualDebug().AddText( 'AutoJumpForwardDisplacementTotal', "Forward displacement total: " + FloatToString(accumulatedForwardDisplacement), thePlayer.GetWorldPosition() + Vector( 0.f,0.f,2.2f ), true, , Color( 0, 0, 255 ) );		

		if(theGame.GetInGameConfigWrapper().GetVarValue('NewHorseControls', 'UseNewControls') == "false" && !thePlayer.GetIsHorseRacing() && !PerformNavDataTest() && !isInJumpAnim ) 
		{
			if( PerformInclinationTest( rl, fb ) && PerformWaterTest( rl, fb, waterDepth  ) ) 
			{
				ToggleSpeedLock( 'OnNavStop', false );
				
				
				
				
				
				
				
				parentActor.SetBehaviorVariable( 'canSlowWalk', 1.0f );
			}
			else if( !isFollowingRoad && !parent.ShouldIgnoreTests() )
			{			
				TriggerNavStop();
			}
			else
			{
				ToggleSpeedLock( 'OnNavStop', false );
				
				
				parentActor.SetBehaviorVariable( 'canSlowWalk', 1.0f );
			}
		}
		else if (theGame.GetInGameConfigWrapper().GetVarValue('NewHorseControls', 'UseNewControls') == "true" && theGame.GetInGameConfigWrapper().GetVarValue('NewHorseControls', 'AutoJump') == "true"
		 && !thePlayer.GetIsHorseRacing() && !parent.isCart && currSpeed >= GALLOP_SPEED  )
		{	
			if (!isFollowingRoad && (speedRestriction == CANTER_SPEED) && !isInJumpAnim && !PerformNavDataTest() && PerformAutoJumpTest2(rl, fb) && PerformWaterJumpTest() && PerformFallJumpTest() && PerformInclinationTest(rl, fb))
			{
				currentUpdatePosition = parentActor.GetWorldPosition();

				if (currSpeed == GALLOP_SPEED)
				{
					displacementToleranceFactor = 0.8;
				}
				else if (currSpeed == CANTER_SPEED)
				{
					displacementToleranceFactor = 1.5;
				}

				if (accumulatedForwardDisplacement > 5.f && (forwardDisplacement < (dt * currSpeed) * displacementToleranceFactor))
				{
					isInAutoJump = true;
					accumulatedForwardDisplacement = 0;
					Jump();
				}
			}
			else if (theGame.GetInGameConfigWrapper().GetVarValue('NewHorseControls', 'AutoStop') == "true" && !validSteeringCorrectionFound)
			{
				AutoStopIfNeeded(speedFactor);
			}
		}
		else if (parent.isCart && !(PerformInclinationTest( rl, fb ) || PerformWaterTest( rl, fb, waterDepth )))
		{
			TriggerNavStop();
		}
		else
		{
			if (theGame.GetInGameConfigWrapper().GetVarValue('NewHorseControls', 'AutoStop') == "true" && !validSteeringCorrectionFound)
			{
				if (AutoStopIfNeeded(speedFactor) == false)
				{
					ToggleSpeedLock( 'OnNavStop', false );
				
					
					parentActor.SetBehaviorVariable( 'canSlowWalk', 1.0f );	
				}
			}
			else
			{
				ToggleSpeedLock( 'OnNavStop', false );
				
				
				parentActor.SetBehaviorVariable( 'canSlowWalk', 1.0f );
			}
		}
		
		if( requestJump )
		{
			if( PerformObstructionJumpTest() && PerformWaterJumpTest() && PerformFallJumpTest() )
			{
				Jump();
			}
			else
			{
				if( !isRefusingToGo && parent.isInIdle && CanPlayCollisionAnim() && !isReversing ) 
				{
					parent.GenerateEvent( 'WallCollision' );
					collisionAnimTimestamp = theGame.GetEngineTimeAsSeconds();
				}
				requestJump = false;
			}
		}
		
		if( staminaBreak )
		{
			if ( parent.isCart )
				staminaBreakSpeed = WALK_SPEED;
			else
				staminaBreakSpeed = GALLOP_SPEED;

			if ( staminaCooldownTimer > staminaCooldown )
			{
				staminaBreak = false;
			}
			
			staminaCooldownTimer += dt;
			
			
			if(!isReversing)
				currSpeed = MinF( staminaBreakSpeed, currSpeed );
			
			
			destSpeed = currSpeed;
		}
		
	
		if ( currSpeed != destSpeed )
		{
			
			if(!isReversing)
				currSpeed = destSpeed;
			
			
			if ( currSpeed == MIN_SPEED && !parent.isInIdle )
				isSlowlyStopping = true;
			else
				isSlowlyStopping = false;
		}
		
		parent.InternalSetSpeedMultiplier( 1.f );
		parent.InternalSetSpeed( currSpeed );
		
		
		if(parent.lastRider == thePlayer)
		{
			parent.SetDistanceBasedSpeed( VecDistance(cachedPos,parent.GetWorldPosition()) );	
			cachedPos = parent.GetWorldPosition();
		
			if(isReversing)
				parentActor.SetBehaviorVariable( 'reverse', 1.0f );	
			else
				parentActor.SetBehaviorVariable( 'reverse', 0.0f );	
		}
		
		

		
		CalculateSoundParameters( dt );
		thePlayer.SoundParameter( "horse_speed", currSpeedSound, 'head' ); 
		actorParent.SoundParameter( "horse_stamina", actorParent.GetStatPercents( BCS_Stamina ) * 100 ); 

		previousUpdatePosition = parentActor.GetWorldPosition();
	}


// Original CDPR calculations; only the controlled horse forward-axis read changes.
@replaceMethod(W3HorseComponentStateExploration)
function AutoStopIfNeeded(speedFactor : float) : bool
	{
		if (!isFollowingRoad && !parent.ShouldIgnoreTests() && !PerformInclinationTest( rl, fb) && !PerformFallJumpTest())
		{
			TriggerNavStop();
			return true;
		}

		if (!PerformWaterTest(theInput.GetActionValue( 'GI_AxisLeftX' ), GARHorseForwardAxis(parent), GetSubmergeDepth()))
		{
			TriggerNavStop();
			return true;
		}

		return false;
	}
