namespace example_item {
    editor::Definition definition(const editor::ItemInput &in input) {
        editor::Definition result;
        result.target_name = "example_item";

        editor::Variant variant;
        variant.id = "standard";
        variant.name = "Example item";
        variant.tooltip = "Unfinished item using a cube as its editor placeholder.";
        variant.icon = "example_item.example_item:icon";
        variant.models.insertLast(editor::Asset("cube:prev_cube_mdl"));
        result.variants.insertLast(variant);
        result.voxels.insertLast(editor::Voxel());
        return result;
    }
}
