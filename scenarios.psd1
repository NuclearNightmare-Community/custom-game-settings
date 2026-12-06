# The driver scenarios of run.ps1, one entry each (UI design system story 40): run.ps1 (-Scenario's validation, the VM-only
# refusal, the host time limit), deploy.ps1 and check.ps1 read this file, and the unit tests load it.
#   VmOnly         why only the VM runner can run it (absent: it runs on the host too).
#   HostLimit      the run's time limit in seconds on the host; the VM's is Get-NNBSpTimeout of it, x1.5.
#   MeasuredVmSec  (the screen parts, story 40) the VM run time measured when the limit was set: HostLimit x 1.5 is about
#                  1.5 x this. Re-measure and change both when a part gets longer.
#   Parts          (the screen scenarios) the parts of the screen flow it runs, in the driver's order: opens, tabs, rows,
#                  enemies, marks, theme. `screen` runs all of them in one launch. The driver (main.lua SCENARIOS), check.ps1
#                  ($screenPart) and the README table carry the same lists.
# Note: the scenario named 'keys' shadows the hashtable's .Keys property here; list the names with GetEnumerator().
@{
    'scaled'            = @{ HostLimit = 900 }
    'flip'              = @{ HostLimit = 900 }
    'per-enemy'         = @{ HostLimit = 900 }
    'default'           = @{ HostLimit = 900 }
    'clash'             = @{ HostLimit = 900 }
    'cold'              = @{ HostLimit = 900 }
    'cold-zero'         = @{ HostLimit = 900 }
    'frostbite'         = @{ HostLimit = 900 }
    'frostbite-zero'    = @{ HostLimit = 900 }
    'tokens-more'       = @{ HostLimit = 900 }
    'tokens-fewer'      = @{ HostLimit = 900 }
    'cold-whiteout'     = @{ HostLimit = 900 }
    'presets'           = @{ HostLimit = 900 }
    'spread'            = @{ HostLimit = 2400 }
    'spread-grab'       = @{ HostLimit = 2400 }
    'signal'            = @{ HostLimit = 900; VmOnly = 'real clicks, drags and typing over two launches' }
    'no-core'           = @{ HostLimit = 300; VmOnly = 'a copy without core' }
    'old-core'          = @{ HostLimit = 300; VmOnly = 'a copy with an older core' }
    'boss'              = @{ HostLimit = 900 }
    'boss-default'      = @{ HostLimit = 900 }
    'tokens-classified' = @{ HostLimit = 900 }
    'insta-kill'        = @{ HostLimit = 900 }
    'insta-kill-boss'   = @{ HostLimit = 900 }
    'tabspike'          = @{ HostLimit = 900; VmOnly = "real clicks and keys (story 21's spike)" }
    'cardgc'            = @{ HostLimit = 900; VmOnly = "real clicks (story 36's card images across a collection)" }
    'keys'              = @{ HostLimit = 900; VmOnly = 'real keys with Ctrl and Shift held (UI design system story 38)' }
    'tree'              = @{ HostLimit = 300; VmOnly = 'real clicks on the World Settings tabs (game update V8.3.3 story 7)' }
    'hints'             = @{ HostLimit = 900; VmOnly = 'real clicks on the hint bars (UI design system story 39)' }
    # screen: 1800 s in the VM (runs took ~1500 s, 2026-11-30)
    'screen'            = @{ HostLimit = 1200; VmOnly = 'real clicks, a drag and typing'; Parts = @('opens', 'tabs', 'rows', 'enemies', 'marks', 'theme') }
    # The parts of screen, each a launch of its own (story 40). HostLimit = the measured VM time (filled in below).
    'screen-opens'      = @{ HostLimit = 380; MeasuredVmSec = 380; VmOnly = 'real clicks, a drag and typing'; Parts = @('opens') }
    'screen-tabs'       = @{ HostLimit = 180; MeasuredVmSec = 180; VmOnly = 'real clicks, a drag and typing'; Parts = @('tabs') }
    'screen-rows'       = @{ HostLimit = 290; MeasuredVmSec = 290; VmOnly = 'real clicks, a drag and typing'; Parts = @('rows') }
    'screen-enemies'    = @{ HostLimit = 330; MeasuredVmSec = 330; VmOnly = 'real clicks, a drag and typing'; Parts = @('enemies') }
    'screen-marks'      = @{ HostLimit = 330; MeasuredVmSec = 330; VmOnly = 'real clicks, a drag and typing'; Parts = @('marks') }
    'screen-theme'      = @{ HostLimit = 280; MeasuredVmSec = 280; VmOnly = 'real clicks, a drag and typing'; Parts = @('theme') }
}
