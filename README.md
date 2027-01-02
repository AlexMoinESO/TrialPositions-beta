# TrialPositions — Public Beta

**Create, customize, manage and share assignments in The Elder Scrolls Online.**

![Game](https://img.shields.io/badge/Game-The%20Elder%20Scrolls%20Online-gold)
![Language](https://img.shields.io/badge/Language-Lua-000080?logo=lua)
![License](https://img.shields.io/badge/License-Non--Commercial-blue)
![Development](https://img.shields.io/badge/Development-AI--Assisted-purple)
![Version](https://img.shields.io/badge/Version-2.6.0%20Beta%203-orange)
![Status](https://img.shields.io/badge/Status-Public%20Beta-orange)

> [!WARNING]
> This is a public pre-release of TrialPositions 2.6.0. In-game regression testing is still required. Bugs, unexpected behavior and compatibility issues may occur.
>
> Back up your TrialPositions saved data before installing the Beta, especially if you intend to return to the stable version. For regular use, the [latest stable release](https://www.esoui.com/downloads/info5252) is recommended.

## Overview

TrialPositions is an addon for The Elder Scrolls Online (ESO), designed to simplify the organization and management of player assignments for Trial and non-Trial content.

The addon provides role-aware positions, reusable assignment templates, customizable designs and tools for managing and sharing assignments within groups.

Version 2.6.0 introduces encounter-based assignment organization, expanded Trial support, improved management tools and category-aware assignment transfers, building on the performance improvements of version 2.5.0.

## What's New in 2.6.0

<img align="right" width="270" alt="TrialPositions Beta Preview" src="https://github.com/user-attachments/assets/a3910824-55a6-44e9-876b-ff70942cab2a" />

- **Expanded Trial Support** — Added Sanctum Ophidia and Opulent Ordeal (Night Market) to Trial selectors, custom assignment workflows and zone detection. Both Trials support custom assignments; Sanctum Ophidia now also includes a default 2 Groups template, while Opulent Ordeal has no default templates.
- **Encounter-Based Categories** — Built-in and custom assignments are grouped by boss or encounter. Assignments without a specific encounter appear under General.
- **Custom Headings & Organization** — Use **Manage > Organize** to create custom headings, reorder categories and assignments, move assignments between categories, and control their visibility. The same organization options are available for Non-Trials.
- **Improved Assignment Editor** — Select a Trial and category when creating or editing an assignment. Copied templates can retain their original category.
- **Category-Aware Import & Export** — The new `TPA BUNDLE;3` format preserves category information, including custom headings. Legacy export codes remain available for older compatible addon versions.
- **Improved Bin** — Deleted custom assignments retain their category, visibility, list position and saved player placements for restoration. If the original custom heading has been deleted, restored assignments return to General.
- **Refined User Interface** — Redesigned Organize and Bin views, compact rows, context menus, improved dropdown positioning and more consistent dialog behavior.
- **Standardized Built-In Assignments** — The 38 existing built-in assignment names have been standardized, with internal assignment IDs separated from display names.
- **Internal Refactoring** — Lua modules have been reorganized by responsibility, with shared assignment operations and UI components extracted into dedicated modules.

**Beta 3:** Consolidated the assignment engine for all built-in and custom assignments. Roles, flexible slots, locks, manual assignments, drag-and-drop and shuffle now share the same rules. Trial and encounter definitions are centralized, and assignment layout, rendering, dialogs and transfer primitives are reused across workflows. Fixed a custom Any-slot issue when a fixed role becomes vacant. All 39 default templates, existing data formats and saved layouts are retained. Offline regression testing has been completed; testing in the ESO client remains required.

**Beta 2:** Added a role-aware 2 Groups assignment for Sanctum Ophidia (Group 1: 1 tank, 1 healer, 4 DDs; Group 2: 1 flexible slot, 1 healer, 4 DDs). Corrected the release identification in-game and in feedback mail, hardened design transfer name/color validation and preserved unique design names through export and re-import. The transfer formats and SavedVariables schema are unchanged. Offline regression testing has been completed; testing in the ESO client remains required.

See the [Changelog](TrialPositions/Changelog.txt) for the complete list of changes, fixes and compatibility notes.

<br clear="all" />

## Features

- **Trial & Non-Trial Assignments** — Organize player positions and assignments for different types of content.
- **Role-Aware Positions** — Manage player placements based on group roles.
- **Custom Assignments** — Create, customize and organize your own assignments.
- **Reusable Templates** — Save and reuse assignments across different groups and encounters.
- **Group Integration** — Manage player placements, group assignments and position locks.
- **Chat Integration** — Share assignments through in-game group chat.
- **Import & Export** — Exchange assignments and designs using supported transfer formats.
- **Appearance Customization** — Personalize the interface with custom designs and color palettes.
- **Persistent Data** — Retain assignments, designs, player placements, layout preferences and settings between sessions.
- **Performance Optimization** — Virtual scrolling, reusable UI controls and optimized group and interface updates.

## Installation

1. Obtain the public Beta ZIP archive.
2. Exit The Elder Scrolls Online and back up your existing TrialPositions saved data in the SavedVariables directory:

   `Documents/Elder Scrolls Online/live/SavedVariables/`

3. Extract the downloaded ZIP archive.
4. Replace the existing `TrialPositions` addon folder (if installed) with the Beta folder in your ESO AddOns directory:

   `Documents/Elder Scrolls Online/live/AddOns/`

   Do not merge the old and new addon folders, as the Lua module structure has changed.

5. Start The Elder Scrolls Online and enable TrialPositions in the AddOns menu.

## Commands & Keybindings

| Command | Description |
|---|---|
| `/tp` | Toggle the TrialPositions main window |
| `/tpsettings` | Open the TrialPositions settings |

A customizable keybinding for toggling the main window is available in the ESO Controls menu under **TrialPositions**.

## Compatibility

| Item | Beta information |
|---|---|
| Version | 2.6.0 Beta 3 |
| Release channel | Public Beta |
| Date | 2027-01-02 |
| AddOnVersion | 23072 |
| Manifest API target | 101051 |
| Previous stable version | 2.5.0 |
| SavedVariables | `TrialPositions_SavedVars` |

- Existing saved assignments, player placements, locks, designs and settings are intended to remain compatible. Older built-in assignment IDs and layout references are migrated on load.
- Existing `TPA`, `TPCA4` and `TPD` transfer codes remain readable.
- Category-aware `TPA BUNDLE;3` exports require this Beta or a compatible later version.
- Legacy assignment exports omit categories for compatibility with older supported versions.
- Compatibility and migration behavior still require in-game regression testing. Downgrading with Beta-modified SavedVariables is not guaranteed to preserve all data or preferences.

## Downloads

The public Beta is intended for testing and is not the latest stable release.

- [GitHub — Latest Stable Release](../../releases/latest)
- [GitHub — All Releases](../../releases)
- [ESOUI — TrialPositions](https://www.esoui.com/downloads/info5252)

## Dependencies

TrialPositions does not declare any external library dependencies in its addon manifest.

## Project Structure

| File / Directory | Purpose |
|---|---|
| `TrialPositions/` | Main addon directory |
| `TrialPositions.lua` | Addon initialization and slash commands |
| `TrialPositions.txt` | Addon manifest and version information |
| `data/core/` | Shared data, utilities and built-in assignment functionality |
| `data/services/` | Group integration, runtime events and chat functionality |
| `data/ui/` | Main interface, categories, assignment rendering, navigation and scrolling |
| `data/custom/` | Custom assignments, dialogs, management and import/export |
| `data/themes/` | Appearance settings, design management, palettes and design transfers |
| `data/textures/` | Custom interface textures |
| `data/Bindings.xml` | In-game keybindings |
| `Changelog.txt` | Version history and release notes |
| `LICENSE.txt` | License and legal notices |
| `AI Disclosure.txt` | AI development disclosure and history |

All addon files are located within the `TrialPositions/` directory.

## Versioning & Releases

Each published version is identified by its own Git tag and GitHub release.

- **Stable releases:** `vX.Y.Z`
- **Pre-releases:** `vX.Y.Z-beta.N`

The latest stable version is available through the GitHub Releases section. Public Beta builds are intended for testing and may be distributed separately.

For detailed information about new features, improvements, bug fixes and compatibility changes, see the [Changelog](TrialPositions/Changelog.txt).

## Development & AI Disclosure

TrialPositions is developed primarily with the assistance of artificial intelligence, supported by a custom development framework created by the author.

The framework is intended to improve consistency, maintainability, documentation, version management and future development. This Beta was rebuilt using ESOADDONS_AI_Dev_Kit 1.0.

The author performs in-game testing but has no formal programming background. AI-assisted development and testing do not replace an independent technical audit or guarantee error-free operation.

The AI Disclosure included with this public Beta retains the previous stable release's development history.

For further information, including the AI development history, see the [AI Disclosure](TrialPositions/AI%20Disclosure.txt).

## Beta Testing & Feedback

Feedback, suggestions and bug reports are welcome. Testing should particularly focus on:

- Existing SavedVariables and assignment migration from the stable version.
- Trial selection, automatic zone detection and encounter categories.
- Creating, editing, reordering, hiding and moving assignments and custom headings.
- Bin operations, including restoring assignments after their original heading has been deleted.
- Category-aware and legacy import/export, including transfers to and from older compatible versions.
- Role-aware player placements, locks, group updates and chat sharing.
- Appearance settings, scrolling, dropdowns and dialog behavior.

When reporting an issue, please include:

- TrialPositions version and previous version, if upgrading.
- Description of the issue and affected Trial or feature.
- Steps to reproduce the issue.
- Expected and actual behavior.
- Relevant Lua error messages.
- Screenshots, if applicable.

## License

Copyright © 2026 @AlexMoin

TrialPositions is distributed under a **Custom Non-Commercial License**.

You are permitted to use, inspect, modify, customize, redistribute and reuse the source code, subject to the applicable license conditions.

Commercial sale and paid access are prohibited. Voluntary donations are permitted. Attribution is appreciated but not required.

See the full [LICENSE](TrialPositions/LICENSE.txt) for all permissions, restrictions and legal notices.

## Author & Acknowledgements

**Original author and creator:** @AlexMoin

Special thanks and acknowledgements to:

- **@Blisk7** — Beta testing, valuable feedback and great ideas that help shape the development of TrialPositions.
- **DDPositions** by **@Konten** — The original inspiration behind TrialPositions. Special thanks to Konten for his pioneering work on position assignments and his contributions to the ESO community.
- **[DebuffTracker](https://www.esoui.com/downloads/info4030.html)** by **@SkullElf** — Inspiration for the visual design, color palette and overall UI presentation.

## Disclaimer

This addon is provided "AS IS", without warranty of any kind.

This addon is not created by, affiliated with, or sponsored by ZeniMax Media Inc. or its affiliates.

The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.

[Official ZOS Add-on Terms](https://account.elderscrollsonline.com/en-us/add-on-terms)

---

**TrialPositions — Create. Customize. Organize. Share.**