# BGNext Design Language

BGNext uses a dense, translucent, dark interface designed to remain readable while the player can still see the game world. Its visual structure is adapted from the single-accent, surface-ladder, hairline-border principles documented in VoltAgent's MIT-licensed [Linear DESIGN.md](https://github.com/VoltAgent/awesome-design-md/blob/main/design-md/linear.app/DESIGN.md), translated to the constraints of World of Warcraft Lua frames.

## Atmosphere

- Quiet, precise and data-first; the table is the product.
- Translucent navy-black surfaces preserve battlefield visibility.
- Depth comes from small changes in surface value and 1px borders, never shadows, glow, gradients or decorative models.
- Dense information is acceptable; competing accents are not.

## Semantic colors

The preview theme is the default when the player has never chosen one (no saved `uiTheme`). An explicit choice of classic is kept and looks as it always has. Both looks live behind the appearance theme (settings tab 外观预览, ids `classic` / `preview`); preview tokens come from `UITheme.tokens.preview`.

### Palettes

The preview theme has two colour sets, chosen under 设置 → 外观预览 → 配色 and saved as `settings.uiPalette`. **Black (黑色) is the default** (`UITheme.DEFAULT_PALETTE`, the single place that names it); deep blue (深蓝) stays selectable and is byte-identical to the earlier preview colours. A missing, empty or unknown saved value is the default; an explicit pick of either value is always kept and nothing is written on load. Classic never reads a palette. The hex table below is the deep-blue set; black replaces it token by token:

| Token | Black | Deep blue |
| --- | --- | --- |
| side / window / panel | `#0E0E0E` / `#141414` / `#1E1E1E` | `#0B1220` / `#101A2C` / `#15223A` |
| control / sky | `#262626` / `#2E2E2E` | `#1C2B47` / `#22345A` |
| controlEdge (non-text edge, >= 3:1) | `#6B6B6B` | `#5A7099` |
| accent (gold alias follows it) | `#3BA3C4` | `#F5B230` |
| text / textDim / textMuted | `#F2F2F2` / `#BBBBBB` / `#9C9C9C` | `#F2F6FB` / `#BAC6D8` / `#9AA7BD` |
| border | `#333333` | `#2E4366` |

Status colours (success, warning, danger), on-accent text and equipment quality / class colours are the same in both. Button states, text roles and the ledger border are derived from the active tokens, so a palette switch repaints live.

| Role | Hex | Use |
| --- | --- | --- |
| Brand / accent | `#F5B230` | The only accent: selection, focus, hover rows in menus. Cyan is retired |
| On accent | `#0A0D14` | Text and icons on a gold fill |
| Primary text | `#F2F6FB` | Emphasized labels and values |
| Secondary text | `#BAC6D8` | Boss names, hints, metadata |
| Tertiary text | `#9AA7BD` | Disabled and inherited values |
| Side | `#0B1220` | Darkest surface, navigation rail |
| Window | `#101A2C` | Window ground |
| Panel | `#15223A` | Cards, popups, menus, list rows |
| Control | `#1C2B47` | Buttons, toggle tracks |
| Sky | `#22345A` | Headers, hovered and selected controls |
| Danger | `#FF8098` | Destructive actions and missing-ledger warning |
| Success | `#38C878` | Confirmed completion only |

White overlays express emphasis over any surface: hairline 10%, hover 6%, selected 11%.

Equipment quality colors and Blizzard class colors remain authoritative data colors. They must never be reused for navigation, Boss grouping, decoration or arbitrary headings.

## Typography

- Type ladder: window title 18, section title 15, heading 14, body and control 13, table and caption 12. Buttons never outgrow classic: 13px, no outline, restored on switching back. Long-form reading (About, guide text) may stay at 14.
- Preview typography table (use these roles with `applyLabel`, `applyInk` or `applyText`, never a literal size or colour):

  | Role | Size | Colour token | Used for |
  | --- | --- | --- | --- |
  | windowTitle | 18 | text | Title band |
  | sectionTitle | 15 | text in panels and popups, accent on settings pages that also draw a section rule | Section headings, status line of a window |
  | heading | 14 | textDim (muted on tinted rows) | Group headers inside lists, long-form About body |
  | body / control | 13 | textDim for prose, text for values the user acts on, accent for gold numbers | Rows, cells, guide text, buttons, inputs |
  | table / caption | 12 | textMuted | Column headers, hints, scope notes, small section headers |
  | Numbers | 13 | accent for money and keys, text for names, success or danger only for state | Amounts, totals |
  | Exception | 10-11 | owner colour | Item-level badges drawn on item icons |
  State colours (success, warning, danger) are kept only where the state carries meaning; the owner's own colour is kept with `color = false`.
- Opacity tokens: windows 94% (`UIStyle.alpha("window")`), popups and menus 97% (`UIStyle.alpha("popup")`). Any ground that carries body text is floored at 85% (`alphaRole` or `body` on `applyPanel`); user transparency sliders (the ledger) are not floored.
- Tooltips: every line has a role (title, body, hint, warn, danger) through `UIStyle.tooltipLine`; preview paints it from the tokens, classic keeps the colour the caller passes. Hint text is always muted.
- Focus: a focused input shows a gold edge (the existing hairline recoloured, no extra texture). Esc closes every top-level BGNext window; inner panels of the ledger close with the ledger.
- Empty states say what to do next, never just "nothing here". Discoverability of the preview theme is a one-line pointer in the About window, never an automatic popup.
- Overview rows: a single shared 11% white wash follows the pointer across the whole row. Sliders: a gold filled segment runs from the left end to the thumb centre, anchored to the thumb.
- Use one font voice. Hierarchy comes from size and color, not a different color per section.
- Avoid repeating labels inside every row when a column or mode already explains the meaning.

- Spacing rhythm: 4, 8, 12 and 16 px steps for padding between a panel edge and its content, between rows and between a heading and its first row. Existing geometry is not moved in preview; only new BGNext surfaces follow the rhythm. Guide lines gain 3 px of line spacing in preview (restored in classic).
- State text (status lines, warnings, import summaries) uses the success, warning and danger tokens in preview with the plain 12-13 px voice; the owner keeps its colours in classic. Tooltip detail lines go through `UIStyle.tooltipLine` (body textDim, hint textMuted); title lines and item hyperlinks stay native. Multi-line text boxes are plain 13 px primary text. Still 尚待游戏内验收.
- Minimap menu: square, rows get a soft 11% white band and a 2px gold marker on the left edge on hover; text stays primary and the icon turns gold. Still 尚待游戏内验收.

## Controls

- Corners are square everywhere, with 1px hairlines. The only rounded shape is the toggle: a 36x18 pill track (accent when on, control grey with a quiet edge when off) with a round white 14px knob, drawn from our own anti-aliased white TGAs (`Media/textures/toggle-pill.tga`, `toggle-knob.tga`, generated by `tools/gen-toggle-textures.py`) tinted with vertex colours (stepped capsule if the textures cannot be created).
- Ordinary button: Control surface, hairline border, primary or restrained gold text where legacy affordance requires it.
- Hover: Sky surface (or a 6% white wash on rows), brighter hairline, primary text.
- Selected: a 2px gold bar on the row edge plus an 11% white wash; buttons use a gold hairline.
- Menu hover: full gold row with on-accent text and icon.
- Disabled/inherited: Panel surface, secondary or tertiary text.
- Destructive action: danger color only when the action is currently available; hide inactive row-level delete controls.
- List navigation: no prominent box around every row. Normal rows use a nearly invisible hairline; only hover and selected rows gain emphasis.

## Layout and spacing

- Base unit: 4px. Preferred gaps: 4, 8, 12, 16.
- Preserve the one-screen ledger, reconciliation and wishlist grids.
- Use empty translucent canvas as whitespace instead of inserting decorative panels.
- Reuse existing row pools and fixed object budgets. Styling must not add recurring timers, OnUpdate handlers or per-row decorative textures.

## Do

- Let item quality and class colors communicate game data.
- Keep ordinary Boss names and structural labels neutral.
- Make selection obvious through one accent and surface lift.
- Keep focus and hover states reversible on classic and preview themes. Preview is the default only when no theme has been saved; an explicit classic choice is kept. The appearance tab (外观预览) is the switch; it changes visuals only.
- Draw with solid colour textures; the minimap right-click menu is square in both themes.

## Do not

- Give every Boss, column or section a different saturated color.
- Use boss models, glow, atmospheric gradients or animated decoration behind tables.
- Show a red clear icon when no explicit value exists.
- add visual objects in proportion to the number of items when a pooled or shared treatment is possible.

## Phase 2 (in progress, preview only)

Done behind 外观预览: settings page skin (text tabs, capsule toggles, thin sliders, hairlines), 22px title bands on the bill window, auction queue and settlement windows (`UIStyle.applyTitleBand`), auction price page, settlement filters, equipment filter, wishlist, leader tools, thin scroll bars on the bill boss lists. White-overlay alphas (hairline, hover, selected) always come from `UITheme.tokens.preview.overlays` through `UIStyle.overlay`; never write a literal alpha.

Settings window (preview, 20261206): every page is walked once per theme switch. BG.CreateButton buttons lose native glow and pushed art (`UIStyle.applySettingsButton`); the current choice of a button group (sort order, feature mode) is the selected palette plus a 2px gold base bar (`UIStyle.setButtonSelected`). Every check on a page is the shared capsule toggle; page labels drop the outline and cap at 14 (`UIStyle.applyFontOnly`); a whole-green upstream heading becomes a gold section title. 功能管理: gold section headers over a hairline rule, a muted 「必需」 tag in the toggle column, the description under the name in textMuted 13, row height following the wrapped description.

Still open; do not leave these half-wired:

- Settings left rail (phase 3).
- Login update popup in `Core/BiaoGe.lua` (upstream file).
- Navigation tabs (preview, 20261206, Ellesmere-derived): tab strips are text tabs, not buttons. Inactive textMuted, hover textDim, selected white over a 2px gold underline; no fill or frame (`UIStyle.applyNavigationTab`, `UIStyle.paintTabs`). Covers the bill module and raid strips, the auction price raid/mode bars and leader tools. A disabled selected tab stays selected through hover. The raid strip underline is the shared hairline. Disabled controls are dimmer than textMuted (#7D8AA3). Long lists use 3% alternate-row bands (`UIStyle.setRowBand`) instead of separators. Small section headers inside a window are caption 12 textMuted. Title-bar links (设置, 通知移动 …) share the 说明书 textDim voice. Still 尚待游戏内验收.
- Bill grid (preview, 20261206, `LedgerGridSkin`): each 装备/买家/金额 cell keeps its geometry; the template border is hidden by alpha and a flat cell (white 4% ground, 14% hairline edge, 2px gutters) is drawn inside the old footprint. Focus recolours the edge gold, hover lifts the ground to 7.5%. Column headers are textMuted 13 without outline; 净收入 and 人均工资 values are gold on a gold-tinted cell; 支出 amounts use the success token. Built lazily per raid, hook-only, restored exactly in classic. Still 尚待游戏内验收.
- Rule: `textMuted` (#9AA7BD) clears the 4.5:1 floor on every surface including the sky band (5.06:1) and a selected row (4.69:1).
- Every phase 2 change is unverified in the game client until accepted.

- Ledger polish (Ellesmere round 5, preview only): a 1px hairline in the gap above every boss block after the first (none above a table start), every second row a touch lighter (hover keeps lifting it), boss names and check-box labels lose their stroke at the same size. No geometry, status-cell colour or script changes.
- Toggle capsule hit area: identical to classic on every axis; the capsule grows from the anchored side and the inset on that side absorbs the width change, and the right inset is extended by the 8px label gap.
- Toggle label (preview only): re-anchored to `LEFT` of the toggle frame's `RIGHT` edge, offset 8px and 0, so the text is vertically centred on the 18px pill with a clear gap; the original label points are captured and restored exactly in classic.
- Ledger cells (round 6, preview only): one 1px bottom divider per cell instead of a full box (neighbouring boxes sat 2px apart and read as doubled lines); focus and the gold key cells keep the full frame; expense rows use the success token for text, ground and divider. Instance tabs (no background texture): textMuted inactive, primary active, 2px gold underline. Boss names: no stroke, line spacing -2.
- Preview-only first-time default for 背景材质透明度 is 0.94 (the window token). A saved or explicit number, including a stored 0.8, is never overwritten. Classic stays 0.8. Right-click restore follows the current theme.
- Round 7 (preview only): the auction-log sidebar uses the window navy at the user's 背景材质透明度; only filled 补贴 rows get the success hairline and tint (empty rows stay neutral and update as they are filled or cleared); the 拍卖记录 title-bar link uses the same utility voice as 说明书/设置 (it is decoration, not an open-state colour).
