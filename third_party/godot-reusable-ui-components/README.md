# Godot Reusable UI Components — adapted excerpts

Upstream: https://github.com/Dodoveloper/godot-reusable-ui-components
Pinned commit: `521cd41380eed11ca0852ebffd386a802e6f18b5`
Copyright © 2026 Davide Cortellucci. MIT licence: see `LICENSE` in this folder.

The K2 customization workbench uses two deliberately small adaptations, not the
whole addon: `scripts/ui/components/k2_stateful_button.gd` (a native Button with
observable state and independent focus) and `k2_icon_value_display.gd` (a
composed, formatted live statistic). Their visuals use Kilometer 2's own theme,
RTL typography, icons, and container system. Upstream's `ToggleableDisplay` was
reviewed but not integrated: the garage is not a modal and already has a host
that owns focus and navigation.
