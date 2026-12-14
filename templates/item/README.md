# Create an item package

This is a copyable starter, not a loaded item. It uses a stock cube model and
icon as editor placeholders. **Export deliberately fails until you implement
your item's game behavior.** It does not inherit cube/dropper behavior.

## Get started

From the repository root:

```powershell
Copy-Item packages\templates\item packages\items\my_item -Recurse
```

1. Rename `items\example_item` to `items\my_item`. Replace `example_item` with
   `my_item` throughout its JSON and scripts, including paths and function names.
   Change the display labels too. The definition ID is derived as `my_item.my_item`;
   no separate type or class identifier is needed.
2. Choose a supported editor model and change the icon and footprint in
   `definition.as`. Put icons and export files in `resources` and list them in
   `item.json` under `resources`.
3. Implement your behavior in the files below. Add each new script to `scripts`
   and each callback to `entrypoints` in `item.json`; a function alone is not
   automatically called.
4. Restart Daedalus to load your changes. Check placement, selection, deletion,
   save/open, undo/redo, and export for your finished item.

## Where things go

```text
my_item\
  README.md
  package.json
  items\
    my_item\
      item.json
      scripts\
        definition.as
        lifecycle.as
        presentation.as
        export.as
      resources\
        icons\
          icon.png
```

`package.json` lists dependencies and child items. `item.json` lists that child's
properties, saved internal values (`durable_fields`), scripts, callbacks, and
resources. Put defaults in the JSON rather than repeating them in scripts.
List scripts relative to `scripts/`, such as `"scripts": ["export.as"]`, and
group resources by type under `resources`; `"file": "icon.png"` in `icons`
refers to `resources/icons/icon.png`. Use `/` in JSON
paths, including `"items": ["my_item/item.json"]`; do not repeat the
`items/`, `scripts/`, or `resources/<type>/` prefix. A file can instead be relative to an
additional resource root. The Portal 2 resource root searches its mounted loose
files and VPKs, including DLC. Game-supplied export resources may declare an
`id` and `engine_path` without a `file`. Icons do not need an engine path.

Scripts refer to declared resources by qualified ID, such as
`example_item.example_item:icon` or `cube:prev_cube_mdl`.
Export scripts use `resource::engine_path`, `resource::material_name`, or
`resource::vscript_name` when an engine name is needed. `material_name` omits
the `.vmt` suffix for brush and overlay materials; `resource::material_path`
retains it for entity fields that require a material file. Use
`resource::sound_name` for sound-relative filenames. Item packages can use
resources from every library automatically, in addition to their own resources
and those of directly declared package dependencies.

| File | What belongs here |
| --- | --- |
| `definition.as` | Palette choices, models, sounds, animation mappings, and basic footprint. |
| `lifecycle.as` | Placement, restoration, deletion, and creating related items. The starter needs no extra placement edits. |
| `presentation.as` | Drawing, guides, handles, and choosing animations. |
| `export.as` | Game entities, brushes, instances, and wiring. Replace the starter's explicit error. |
| `editing.as` (optional) | Property changes and coordinated move/rotate behavior. |
| `geometry.as` (optional) | Custom occupancy, mounting checks, and placement errors. |

Add optional files only when needed. Keep resources and item-specific tests beside
their child in `resources` and `tests`. Replace this README with notes about your item.

## Optional visual effects

Add toggle buttons to Graphics / Visual Effects in your root `package.json`:

```json
"visual_effects": [
  {"id": "sparkles", "label": "Item sparkles", "default": true}
]
```

IDs are local to the package; the editor qualifies this example as
`my_item:sparkles`. Toggles save immediately and remain independent of display
Apply/Cancel. Additional toggles scroll when needed. Only loaded packages
contribute controls.

Scene request records can declare `array<string> disabled_scene_details`.
Check `input.disabled_scene_details.find("my_item:sparkles") >= 0` to choose
the disabled presentation. The editor carries all disabled registered effects
through the existing scene cache, so no native settings UI changes are needed.
These are editor preferences, not exported map properties.

## Optional front clearance

Items that need less clear space in front of their mount than their full
mounting support can register a `terrain_clearance` entrypoint in `item.json`.
It returns an `editor::OccupancyPlan` in the same form as `subdivision_footprint`;
its anchor-voxel samples are projected to a conservative rectangular footprint
and extend through the item's anchor voxel. Without it, existing occupancy
and terrain-edit behavior is unchanged.

Forward terrain edits outside the clearance leave the item in place. Edits
that reach its clearance move it together with its full mounting support.
Carving that reaches the mounting support moves the item and continues the
existing solid and empty columns around it down through the support. Required
backing is checked at the destination, including the solid exterior. Placement and settling also use the clearance in front,
while backing and item-to-item occupancy are unchanged. For an example, see
the laser catcher and emitter entrypoints, which reuse their 64-unit subdivision
samples.

## Follow existing examples

Use lowercase `snake_case` for folders, package/child IDs, namespaces, and
functions. Name files after their job, not `helpers.as` or `misc.as`. Preserve
required engine names and use named events such as `editor::ANIM_REAPPEAR`.

The cube package shows how this grows without a new layout:

- `packages\items\cube\items\cube` and `items\dropper` are two children shipped
  together. Root `scripts\lifecycle.as` coordinates their pairing.
- Its `scripts\definitions.as` supplies model choices and maps named animation
  events to model sequence numbers. Each child's `presentation.as` chooses playback.
- Each child's `item.json` declares its user choices using property names that
  describe what they control, such as `SurfaceType` for the rail platform's
  surface choice.

For several children, put each item-specific script under that child’s `items/<id>/scripts` and list it in
the child’s `item.json`. Add package-root `scripts` and `resources` only for shared content.
Library APIs and resources are available to item packages without listing the
libraries in `dependencies`. Declare other packages there before using their
resources or public functions. Add `scripts/api.as` with `"api": "api.as"` and
public `exports` only when another package needs them.
See `packages\README.md` for the full script API.

The placeholder icon is copied from `packages\items\cube\resources\cube.png`;
that package credits Valve and Carl Kenner. The model comes from the user's
Portal 2 installation. Replace these placeholders for your own item.
