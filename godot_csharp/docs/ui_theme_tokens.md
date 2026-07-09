# Slime Bottle UI Theme And Tokens

This document is the migration contract for the Godot C# UI design system.
The goal is to make layout, spacing, text, and shared chrome traceable to
tokens while keeping card art, bottle art, and hand feel free enough to stay
expressive.

## Design Pillars

- Readable battle state: size goal, slime state, hand actions, and overlays
  must remain legible before decoration.
- Tactile game UI: buttons should feel pressable, selected targets should glow,
  and card hover/press movement should keep the physical table feel.
- Grid disciplined, art tolerant: common UI follows an 8 point rhythm and a
  12 column scaffold; illustrated panels may keep local anchor ratios when the
  bitmap shape needs them.

## Token Source

- Runtime token source: `res://scripts/UI/UiTokens.cs`.
- Responsive grid source: `res://scripts/UI/UiLayoutMetrics.cs`.
- Shared Godot theme: `res://themes/slime_theme.tres`.
- Debug grid overlay: `res://scripts/UI/GridOverlay.cs`.

## Spacing Scale

Default spacing uses the 8 point grid:

| Token | Value | Use |
| --- | ---: | --- |
| `Space.Xxs` | 4 | Fine optical nudges only |
| `Space.Xs` | 8 | Tight icon/label gaps |
| `Space.Sm` | 16 | Default compact separation |
| `Space.Md` | 24 | Default panel and column gaps |
| `Space.Lg` | 32 | Screen edge and overlay margins |
| `Space.Xl` | 48 | Large modal and hero-like gaps |
| `Space.Xxl` | 64 | Strong section rhythm |

Rule: new margin, padding, and separation values should be on this scale.
Exceptions must be local to art alignment and noted in code or this document.

## Layout Grid

The main battle screen uses a 12 column measuring scaffold.

- Desktop: 12 columns, 24 px gutters, 32 px outer margin.
- Compact widths: 12 columns, 16 px gutters, 16 px outer margin.
- Left HUD measures from 4 columns and clamps for art safety.
- Right HUD measures from 2 columns and clamps for readable status text.
- Center bottle field fills the remaining horizontal space.
- Bottom hand spans the full width and keeps its own custom fan layout.

The `GridOverlay` draws:

- 8 px minor grid lines.
- 64 px major grid lines.
- 12 column guides with the active margin and gutter.

Toggle the overlay with `F9` at runtime, or start with `--show-ui-grid`.

## Size Tokens

| Token | Value | Use |
| --- | ---: | --- |
| `Size.IconButton` | 64 | Top action texture buttons |
| `Size.PileButton` | 128 | Draw/discard piles |
| `Size.EndTurnButton` | 240 x 120 | End turn texture button |
| `Size.ActionButtonMinHeight` | 40 | Small text buttons |
| `Size.ButtonMinHeight` | 48 | Normal text buttons |
| `Size.RewardChoice` | 232 x 148 | Reward choice button |
| `Size.OverlayCard` | 288 x 400 | Card preview in deck overlay |
| `Size.OverlayCardSlot` | 320 x 448 | Flow slot for preview cards |
| `Size.TooltipWidth` | 384 | Simple single-column keyword tooltip text width |
| `Size.TooltipPrimaryWidth` | 336 | Left card/slime description column in split keyword tooltip |
| `Size.TooltipGlossaryWidth` | 304 | Right glossary entry column in split keyword tooltip |

Interactive targets should stay at least 48 px high. High-frequency actions
should prefer 64 px or larger.

## Type Scale

| Token | Value | Use |
| --- | ---: | --- |
| `FontSize.Caption` | 13 | Low-emphasis captions |
| `FontSize.Body` | 16 | Tooltip/body text |
| `FontSize.BodyLarge` | 18 | Compact HUD values |
| `FontSize.Title` | 24 | Overlay and HUD titles |
| `FontSize.Display` | 32 | Large action labels |
| `FontSize.Count` | 36 | Pile count labels |

Card text has a separate scale because it is rendered through `SubViewport` and
must preserve the physical card design.

## Theme Type Variations

The shared theme defines these variations:

- `OverlayPanel`, `TooltipPanel`
- `OverlayButton`, `DangerButton`, `SkipButton`, `RewardChoiceButton`
- `SlimeButton`
- `OverlayTitleLabel`, `OverlaySubtitleLabel`, `MutedLabel`, `GoldAmountLabel`
- `PileCountLabel`, `EndRoundLabel`, `TooltipLabel`

All hover help should use the keyword tooltip layer rather than Godot native
`tooltip_text`. The split keyword tooltip is scene-driven:
`res://scenes/ui/keyword_tooltip.tscn` owns the sticker-collage panel, and
`res://scenes/ui/keyword_tooltip_entry.tscn` owns each right-column glossary
entry.

Use type variations before adding per-node style overrides. Per-node overrides
are allowed for art panels, one-off shader materials, and dynamic selection
glows.

Shadow feel follows the keyword tooltip sticker: dark ink, 4 px softness, and
an 8 x 8 px offset. Texture-backed controls use a separate shadow-only
`TextureRect` behind the original texture with
`res://shaders/texture_shadow_only.gdshader`; hand cards use a duplicated
`StyleBoxFlat` in C# so read-only card previews stay flat.

## Art Exceptions

These are intentionally not fully tokenized yet:

- `card_ui.tscn`: card ratio, SubViewport render structure, halftone dot
  offsets, and border shader padding.
- `bottle_field.tscn`: bottle shell/liquid style and slime anchor slots.
- `aim_progress_panel.tscn` and `round_status_panel.tscn`: bitmap-backed label
  anchors.
- `HandLayoutManager`: card fan arc, hover lift, and selected-card movement.

When touching these files, prefer moving surrounding spacing toward tokens
without breaking the art silhouette.

## Validation

Run these checks after every migration wave when relevant:

- `godot --headless --path godot_csharp -- --self-test`
- `godot --headless --path godot_csharp -- --ui-smoke-test`
- UI screenshots via `--ui-snapshot`, at least `1920x1080` and `1024x720`.
- `rg` audit for remaining `theme_override`, raw sizes, and non-grid spacing.
