namespace editor {
    // Source units per item voxel; input.grid_units may describe a different editor resolution.
    shared enum GridGeometry {
        CELL_SIZE = 128,
        // A distance, distinct from the center's coordinate within a cell.
        HALF_CELL = CELL_SIZE / 2,
        CELL_CENTER = CELL_SIZE / 2
    }

    shared enum DesiredFacing {
        FACING_ANYTHING = 0,
        FACING_UP = 1,
        FACING_DOWN = 2,
        FACING_HORIZONTAL = 3
    }

    shared enum VoxelCollision {
        COLLIDE_NOTHING = 0,
        COLLIDE_SOLID = 1,
        COLLIDE_PHYSICS = 2,
        COLLIDE_ANTLINES = 4,
        COLLIDE_FIZZLER = 8,
        COLLIDE_BRIDGE = 16,
        COLLIDE_GLASS = 32,
        COLLIDE_GRATING = 64
    }

    shared enum HandleType {
        HANDLE_NONE = 0,
        HANDLE_FOUR_DIRECTIONS = 1,
        HANDLE_THIRTY_SIX_DIRECTIONS = 2,
        HANDLE_EIGHT_POSITIONS = 3,
        HANDLE_SIX_POSITIONS = 4,
        HANDLE_FIVE_POSITIONS = 5,
        HANDLE_VERTICAL_CONTROL = 6
    }

    shared class Vector {
        double x = 0, y = 0, z = 0;
        Vector() {}
        Vector(double x, double y, double z) { this.x = x; this.y = y; this.z = z; }
        Vector opAdd(const Vector &in other) const { return Vector(x + other.x, y + other.y, z + other.z); }
        Vector opSub(const Vector &in other) const { return Vector(x - other.x, y - other.y, z - other.z); }
        Vector opMul(double scale) const { return Vector(x * scale, y * scale, z * scale); }
        double dot(const Vector &in other) const { return x * other.x + y * other.y + z * other.z; }
        Vector cross(const Vector &in other) const {
            return Vector(y * other.z - z * other.y, z * other.x - x * other.z, x * other.y - y * other.x);
        }
        bool opEquals(const Vector &in other) const { return x == other.x && y == other.y && z == other.z; }
    }

    shared class Pose {
        Vector cell, forward, normal, offset;
        int phase_x = 0, phase_y = 0, phase_z = 0;
        Pose() { forward = Vector(1, 0, 0); normal = Vector(0, 0, 1); }
    }

    shared class Field {
        string name, value;
        Field() {}
        Field(const string &in name, const string &in value) { this.name = name; this.value = value; }
    }

    shared class Item {
        uint identity = 0;
        string type, child;
        array<string> source_instances;
        Pose pose;
        Vector angles, render_angles, draw_position;
        int handle_state = 0, subtype = 0;
        bool hidden = false;
        bool is_owned = true;
        bool has_preview_color = false;
        uint preview_color = 0;
        array<Field> properties, state;

        string property(const string &in name, const string &in fallback = "") const {
            for (uint i = 0; i < properties.length(); ++i)
                if (properties[i].name == name)
                    return properties[i].value;
            return fallback;
        }
        string saved(const string &in name, const string &in fallback = "") const {
            for (uint i = 0; i < state.length(); ++i)
                if (state[i].name == name)
                    return state[i].value;
            return fallback;
        }
        bool enabled() const { return saved("Enabled", "1") != "0"; }
        bool has_property(const string &in name) const {
            for (uint index = 0; index < properties.length(); ++index)
                if (properties[index].name == name) return true;
            return false;
        }
    }

    // Each item's span coordinates exclude its own pose phase, not the querying item's phase.
    shared class FieldSpan { Vector minimum, maximum, up; }
    shared class SpatialItem {
        Item item;
        string target;
        array<FieldSpan> field_spans;
        array<Item> related;
    }

    shared class ModelInput {
        Item item, partner;
        array<Item> related, partner_related;
        uint modes = 40, selected = 0;
        bool is_hovered = false;
        int viewport_width = 0, viewport_height = 0;
        double zoom_fraction = 0;
        bool is_palette_placement = false;
        int grid_units = 128;
        int storage_units = 128;
        array<RegionFact> region_results;
        array<TerrainCellFact> terrain_facts;
        array<SpatialItem> spatial_items;
        array<SurfaceWalkResult> walks;
        array<ColumnRayResult> column_hits;
        array<Vector> terrain_hits;
        array<Vector> projection_hits;
    }
    // Rays use unphased voxel coordinates and the owning item's grid phase.
    shared class ProjectionRay {
        Vector start, direction;
        uint flags = 0;
        bool stop_at_fields = false;
    }
    shared class ProjectionQueries { array<ProjectionRay> rays; }
    shared class SceneRay { Pose pose; }
    // surface_normal requests the 16 solid 32-unit squares in that voxel face, including item phase.
    // solid_depth tests each column, including the optional border, inward in 32u units.
    shared class TerrainCellQuery {
        Vector cell, surface_normal;
        bool unphased = false, has_surface_normal = false, include_item_surfaces = false;
        bool include_embedded_items = false;
        bool include_solid_border = false;
        int solid_depth = 0;
    }
    shared class TerrainCellFact {
        bool solid = false, occupied = false;
        uint solid_quarters = 0, occupied_quarters = 0;
        uint64 solid_border_quarters = 0;
    }
    shared class TerrainCellQueries {
        array<TerrainCellQuery> cells;
        array<Region> room_clips;
    }
    shared class SceneQueries {
        array<Region> room_clips;
        bool ignores_room_dimensions = false;
        array<SceneRay> terrain_rays;
        array<TerrainCellQuery> terrain_cells;
        array<ProjectionRay> projection_rays;
        array<Region> regions;
        array<string> item_types;
        bool item_relationships = false;
        bool has_item_bounds = false;
        Vector item_minimum, item_maximum;
    }

    shared class Model {
        int index = 0, static_sequence = -1, animated_sequence = -1, body = 0;
        bool absolute_angles = false, has_position = false, extent = false;
        bool highlight = true, portal_clipped = false;
        Vector angles, position, scale = Vector(1, 1, 1);
        uint color = 0xffffffff;
        double overlay_alpha = 1, initial_animation_cycle = 0;
        double spin_degrees_per_second = 0;
    }

    shared class Guide {
        Vector first, last;
        Vector spin_origin, spin_axis;
        uint color = 0, end_color = 0;
        double width = 2, dash_pixels = 10;
        double zoom_width_scale = 0;
        double spin_degrees_per_second = 0;
        bool dashed = false, gradient = false, state_call = false, error_link = false, always_depth = false;
        int world_dash_count = 0;
        Guide() {}
        Guide(const Vector &in first, const Vector &in last, uint color, bool dashed = false) {
            this.first = first; this.last = last; this.color = color; this.dashed = dashed;
        }
    }

    shared class SceneFace {
        array<Vector> vertices;
        uint color = 0;
        array<Guide> guides;
        bool pickable = false;
        Vector pick_cell, pick_normal;
        int pick_offset = 0;
    }
    shared class ScenePlan {
        array<Model> models;
        array<Guide> guides;
        array<SceneFace> faces;
        array<SceneQuad> quads;
        // A portal is counterclockwise from the side that can see its clipped contents.
        array<Vector> portal;
        // Optional convex quad, followed by an optional inner quad hole, for owner glow.
        array<Vector> glow_mask;
    }

    shared class SceneQuad {
        array<Vector> vertices;
        array<uint> colors;
        // Checkerboard quads repeat a 2-by-2 texture using colors[0] and colors[1].
        array<Vector> texture_coordinates;
        bool depth_write = false, grate = false, checkerboard = false, portal_clipped = false;
        bool view_shaded = false;
        Vector view_normal;
        double view_min_brightness = 1;
    }

    shared enum AnimationEvent {
        ANIM_IDLE,
        ANIM_EDITING_ACTIVATE,
        ANIM_EDITING_DEACTIVATE,
        ANIM_ICON_SHOW,
        ANIM_ICON_IDLE,
        ANIM_ICON_HIDE,
        ANIM_ICON_HEART_BREAK,
        ANIM_ICON_HEART_SUCCESS,
        ANIM_ICON_HEART_HAPPY_IDLE,
        ANIM_FALLING_IDLE,
        ANIM_FALLING_EDITING_ACTIVATE,
        ANIM_FALLING_EDITING_DEACTIVATE,
        ANIM_FALLING_TO_GROUND,
        ANIM_GROUND_TO_FALLING,
        ANIM_FALLING_TO_GROUND_EDITING,
        ANIM_GROUND_TO_FALLING_EDITING,
        ANIM_DISAPPEAR,
        ANIM_REAPPEAR
    }

    shared class AnimationInput {
        bool was_editing = false, was_enabled = false, was_visible = true;
        bool initialized = false, restored = false, available = false;
        bool editing = false, enabled = false, preview = false;
        uint identity = 0;
        int active_event = ANIM_IDLE;
        array<int> sequences;
    }

    shared class AnimationCommand {
        string operation;
        int sequence = 0;
        uint item = 0;
        bool hide_on_completion = false;
        int argument = 1;
    }

    shared class AnimationPlan {
        bool editing = false, enabled = false, visible = true;
        array<AnimationCommand> commands;
        void append(const string &in operation, int sequence = 0, uint item = 0,
                    bool hide_on_completion = false, int argument = 1) {
            AnimationCommand command;
            command.operation = operation; command.sequence = sequence; command.item = item;
            command.hide_on_completion = hide_on_completion; command.argument = argument;
            commands.insertLast(command);
        }
    }

    shared class AnimationCompletion {
        bool visible = true, hide_on_completion = false;
        int argument = 1;
    }

    shared class BooleanResult { bool value = false; }

    shared class HandleInput {
        Item item;
        int default_handle = 0;
        int requested_state = 0;
    }

    shared class HandlePlan { int handle = 0, state = 0; string child; }

    shared class SurfaceWalkResult { array<Vector> positions; array<bool> advanced; }
    shared class ColumnRayResult { Vector end; double clear = 0; bool partial = false; }
    shared class SolidCheck { bool solid = false, expected = false; }
    shared class ValidationVoxelFact {
        bool field_one = false, normal_occupied = false, above_occupied = false;
    }
    shared class ValidationInput {
        Item item, partner;
        array<Item> related;
        array<Vector> trace_hits;
        array<bool> embedded_occupied;
        array<bool> terrain_occupied;
        array<SurfaceWalkResult> walks;
        array<ColumnRayResult> column_hits;
        int grid_units = 128;
        uint errors = 0;
        bool collision = false;
        array<SolidCheck> solids;
        int standard_inputs = 0;
        bool anchor_occupied = false;
    }
    shared class ValidationPlan { uint errors = 0; string diagnostic; }

    shared class IndicatorInput {
        bool timed = false;
        int standard_inputs = 0, ordinary_mode = 0;
    }
    shared class IndicatorPlan { int mode = 0; }

    shared class TraceInput {
        Item item;
        bool moving = false, reverse = false;
        Vector hit;
    }
    shared class TraceRequest {
        Pose pose;
        uint flags = 0;
        bool stop_at_fields = false;
    }
    shared class PlacementInput {
        Item item, partner;
        array<Item> related, items;
        Vector hit, reverse_hit;
        array<int> variant_counts;
        array<int> variant_draws;
        array<SurfaceWalkResult> walks;
    }
    shared class ItemConnection {
        uint64 identity = 0;
        uint source = 0, target = 0;
        int kind = 0;
        string relationship;
    }
    shared class PropertyInput {
        Item item, partner;
        array<Item> related;
        string property;
        int standard_inputs = 0;
        Vector hit;
        array<ItemConnection> connections;
    }
    shared class RelatedInput { Item item, partner; array<Item> related, items; }
    shared class EditQueries { array<string> item_types; }
    shared class PoseChangeInput {
        Item item, partner;
        array<Item> related, items;
        array<Vector> trace_hits;
        array<SurfaceWalkResult> walks;
        Vector hit;
        bool rotating = false;
        int selection_state = 0, viewport_event = 0, grid_units = 128;
    }
    shared class ControlPoint { bool present = false; Vector position; }
    shared class ControlPresentation { string adjusting, failure; }
    shared class ControlInput {
        Item item, partner;
        array<Item> related;
        Vector dragged, hit;
        int viewport_event = 0;
    }
    shared class StoredValidationInput { Item item; uint errors = 0; }
    shared class ConnectionInput {
        Item item, partner;
        array<Item> related;
        int standard_inputs = 0;
        int total_inputs = 0;
        uint64 connection = 0;
        uint source = 0, target = 0;
        string relationship;
        bool added = false, restoring = false;
        array<ItemConnection> connections;
    }
    shared class RandomVariantInput { Item item, partner; }
    shared class RandomVariantPlan { array<int> counts; }
    shared class ContinuationPlan {
        bool continues = false;
        uint partner = 0, select_after_placement = 0;
        string target_prompt;
    }
    shared class Edit {
        string operation, key, value, child;
        int64 target = 0, other = 0;
        bool notify = false;
        Pose pose;
    }
    // Field contents and presentation are package values; the host only stores
    // regions and traverses the declared bounded connectivity.
    shared class TerrainField {
        string id;
        int value = 0, texture_index = -1;
        uint tint = 0;
        double height = 1, inset = 0;
        bool omit_ceiling = false;
    }
    shared class FieldFill {
        string operation, id;
        Vector seed;
        int limit_axis = 2;
        bool replace_boundary = false;
        TerrainField boundary, interior;
        array<Vector> directions;
    }
    shared class EditPlan {
        string diagnostic;
        array<Edit> edits;
        array<FieldFill> field_edits;
        void create(int64 reference, const string &in child, const Pose &in pose) {
            Edit edit; edit.operation = "create"; edit.target = reference; edit.child = child; edit.pose = pose;
            edits.insertLast(edit);
        }
        void property(int64 target, const string &in key, const string &in value, bool notify = true) {
            Edit edit; edit.operation = "property"; edit.target = target; edit.key = key; edit.value = value;
            edit.notify = notify; edits.insertLast(edit);
        }
        void state(int64 target, const string &in key, const string &in value) {
            Edit edit; edit.operation = "state"; edit.target = target; edit.key = key; edit.value = value;
            edits.insertLast(edit);
        }
        void move(int64 target, const Pose &in pose, int64 lattice) {
            Edit edit; edit.operation = "move"; edit.target = target; edit.pose = pose; edit.other = lattice;
            edits.insertLast(edit);
        }
        void orient(int64 target, const Pose &in pose) {
            Edit edit; edit.operation = "orient"; edit.target = target; edit.pose = pose;
            edits.insertLast(edit);
        }
        void set_pose(int64 target, const Pose &in pose, int64 lattice = 0) {
            Edit edit; edit.operation = "set_pose"; edit.target = target; edit.pose = pose; edit.other = lattice;
            edits.insertLast(edit);
        }
        void remount(int64 target, const Pose &in pose) {
            Edit edit; edit.operation = "remount"; edit.target = target; edit.pose = pose;
            edits.insertLast(edit);
        }
        void snapshot_pose(int64 target, int64 source, const string &in prefix) {
            Edit edit; edit.operation = "snapshot_pose"; edit.target = target; edit.other = source; edit.key = prefix;
            edits.insertLast(edit);
        }
        void connect(int64 source, int64 target, const string &in relationship) {
            Edit edit; edit.operation = "connect"; edit.target = source; edit.other = target; edit.key = relationship;
            edits.insertLast(edit);
        }
        void retarget_source(int64 connection, int64 source) {
            Edit edit; edit.operation = "retarget_source"; edit.target = connection; edit.other = source;
            edits.insertLast(edit);
        }
        void retarget_target(int64 connection, int64 target) {
            Edit edit; edit.operation = "retarget_target"; edit.target = connection; edit.other = target;
            edits.insertLast(edit);
        }
        void remove(int64 target) {
            Edit edit; edit.operation = "remove"; edit.target = target; edits.insertLast(edit);
        }
        void validate(int64 target) {
            Edit edit; edit.operation = "validate"; edit.target = target; edits.insertLast(edit);
        }
        void handle_state(int64 target, int state) {
            Edit edit; edit.operation = "handle_state"; edit.target = target; edit.value = "" + state;
            edits.insertLast(edit);
        }
        void public_enabled(int64 target, bool enabled) {
            Edit edit; edit.operation = "public_enabled"; edit.target = target; edit.value = enabled ? "1" : "0";
            edits.insertLast(edit);
        }
    }

    shared class Probe {
        Vector cell, minimum, maximum;
        uint collide_type = 0xffffffff, collide_against = 0;
    }
    shared class ProbePlan { bool valid = true; string diagnostic; array<Probe> probes; }
    shared class ProbeInput { Item item, partner; array<Item> related; uint maximum_cells = 0; }
    shared class ProbeResult { bool collided = false; uint first_shape_index = 0; }
    shared class RefreshInput {
        Item item, partner;
        array<Item> related;
        array<ProbeResult> results;
        array<Vector> trace_hits;
    }

    // Rays are traced on their supplied lattice; embedded cells use unphased voxel coordinates.
    shared class TerrainQueries {
        array<TraceRequest> rays;
        array<Vector> embedded_cells;
        array<Vector> occupied_cells;
    }

    shared class SurfaceWalk {
        Vector start, direction, lateral;
        int steps = 0, start_from = -1;
        bool stop_on_failure = true;
        bool requires_surface = true, include_start = false;
        array<Vector> clearance, required_solid;
    }
    shared class SurfaceWalkQueries { array<SurfaceWalk> walks; }
    shared class ColumnRay { Vector start, direction; uint columns = 0; }
    shared class ColumnRayQueries { array<ColumnRay> rays; }
    // A movement plan with no edits rejects the requested target.
    shared class MovementInput {
        Item item, partner;
        array<Item> related;
        Vector requested;
        Pose requested_pose;
        int selection_state = 0, viewport_event = 0, grid_units = 128;
        array<SurfaceWalkResult> walks;
    }
    shared class MovementPlanesInput {
        Item item, partner;
        array<Item> related;
        array<ColumnRayResult> rays;
        Vector camera_forward;
        int grid_units = 128;
    }
    shared class MovementPlane {
        array<Vector> vertices;
        Vector cell, snap_axis;
        int phase_x = 0, phase_y = 0, phase_z = 0;
    }
    shared class MovementPlanes { array<MovementPlane> planes; }

    shared class ItemInput { Item item; }
    shared class ScenePassInput { Item item; uint modes = 40; }
    shared class RelatedPlan { bool single_partner = true, owner = false; }
    shared class EnablementInput { Item item; array<Item> items; bool enabled = true; }
    shared class ChamberModeInput { Item item, partner; array<Item> related; bool cooperative = false; }
    shared class ChamberModeValidation { string diagnostic; }
    shared class Region { Vector minimum, maximum; }
    // Nonempty, half-open absolute 32u-grid regions, before the item's phase.
    shared class EmbeddedRegionsPlan {
        // Solid terrain reserved against other items.
        array<Region> regions;
        // Solid terrain required without reserving it against other items.
        array<Region> terrain_support_regions;
    }
    // Absolute, unphased voxels; half-open sample regions use quarter coordinates
    // within each voxel and contribute all six surface normals.
    shared class OccupiedVoxel {
        Vector position;
        uint collide_type = 0, collide_against = 0;
        bool embedded = false, anchor = false, full = false, may_own_surface = true;
        array<Region> sample_regions;
        array<OccupancyPatch> patches;
        array<VoxelSurface> surfaces;
    }
    shared class OccupancyFact {
        Vector position;
        bool anchor = false, embedded = false;
    }
    shared class OccupancyPatch {
        Vector coordinate, tangent, direction;
        int selector = 0;
    }
    shared class OccupancyInput {
        Item item;
        array<Item> related;
        int grid_units = 128;
        array<SurfaceWalkResult> walks;
        array<ColumnRayResult> column_hits;
        array<Vector> projection_hits;
        array<TerrainCellFact> terrain_facts;
    }
    // Optional subdivision_footprint(ItemInput) returns this plan for texture
    // subdivision only; without it, subdivision uses the item's occupancy.
    // With replace_voxels false, it uses the definition's declared voxels.
    shared class OccupancyPlan {
        bool visible = true, replace_categories = false, replace_voxels = false;
        // Suppress preview terrain at sampled mounting faces for items that subdivide their mounting surface.
        bool opens_mounting_surface = false;
        // Reject placement and extent edits that leave the item's mounting support invalid.
        bool requires_valid_terrain = false;
        bool terrain_is_valid = true;
        // Front clearance depth in 32u layers, measured from the mounting surface.
        int terrain_clearance_depth = 4;
        // Absolute, half-open 32u-grid volumes used for item-to-item occupancy.
        array<Region> occupied_regions;
        // By default these volumes also require empty terrain inside the chamber.
        bool occupied_regions_require_empty_terrain = true;
        // Extra face spacing against peer occupied volumes, in 16u units per axis;
        // padding does not reserve the diagonal space between edges or corners.
        Vector peer_occupancy_padding;
        // Only declared mounting samples must remain within the room; the
        // replacement occupancy may overhang its tangential boundaries.
        bool permits_tangential_overhang = false;
        uint collide_type = 0, collide_against = 0;
        int search_radius = 0;
        array<Region> reservations;
        array<Vector> reservation_voxels;
        array<OccupiedVoxel> voxels;
    }
    shared class SurfaceProbeInput {
        Item item;
        array<Item> related;
        Vector first, second, chamber_origin, chamber_size;
        uint flags = 0;
        array<TerrainCellFact> terrain_facts;
        array<Vector> projection_hits;
    }
    shared class SurfaceProbePlan { bool hit = false; double offset = 0; }
    shared class SurfaceRegistrationPlan {
        bool room_local = false;
        bool supports_mounting = false, stops_projection = false;
        bool exposes_placement_faces = false;
        // All supported anchors must be within 32u laterally and 128u vertically of the owner anchor.
        bool support_within_owner_strip = false;
        int support_order = 0, projection_order = 0;
    }
    shared class RegionFact {
        bool solid = false, occupied = false, inside = false, any_solid = false, embedded_occupied = false;
    }
    shared class ReservationInput { array<RegionFact> regions; }
    shared class GridPlan {
        bool fine_grid = false, occupancy_fit = false, owned_footprint = false;
        // Share the owner's world-space footprint rather than translating it to the helper.
        bool shared_owner_footprint = false;
        bool preserve_drag_grab = false;
        // Allow obstructed moves with normal placement warnings; mounting support is still required.
        bool permits_invalid_movement = false;
        bool permits_tangential_overhang = false;
        bool opposite_facings_equivalent = false;
        string traversable_field;
    }
    // Inclusive 32u bounds along the mounting face's two world-axis tangents.
    shared class SurfaceFootprintPlan {
        int first_minimum = 0, first_maximum = 0, second_minimum = 0, second_maximum = 0;
    }
    shared class SurfaceSelection {
        Vector first, last;
        bool frames_surface = false, offers_terrain_border = false;
    }
    shared class SupportFace {
        int axis = 0, sign = 1, face = 0;
        Vector minimum, maximum;
    }
    shared class SupportFaces { array<SupportFace> faces; }
    shared class Asset {
        string resource_id, texture_resource_id;
        Asset() {}
        Asset(const string &in resource_id, const string &in texture_resource_id = "") {
            this.resource_id = resource_id;
            this.texture_resource_id = texture_resource_id;
        }
    }
    shared class Variant {
        string id, name, icon, tooltip;
        bool in_palette = true, is_palette_hidden = false;
        array<Asset> models;
        array<Field> animations, sounds;
    }
    shared class VoxelSurface {
        Vector position, normal;
        bool has_position = true, has_normal = false;
        VoxelSurface() {}
        VoxelSurface(const Vector &in position) { this.position = position; }
    }
    shared class Voxel {
        Vector position;
        bool embedded = false, anchor = true;
        uint collide_type = 0xffffffff, collide_against = 0xffffffff;
        array<VoxelSurface> surfaces;
    }
    shared class EmbeddedSolid {
        Vector center, dimensions;
        int grid = 5;
    }
    shared class ConnectionPoint {
        Vector position, direction, signage_offset;
        int priority = 0, group = 0;
    }
    shared class GeneratedEndpoint {
        int group = 0, face = 0, support_face = 0, source = 0, tag = 0;
        bool is_surface_clear = false;
        Vector first, second, normal, cell, anchor, support_normal, support_cell;
    }
    shared class EndpointGroupInput {
        Item item;
        array<Item> related;
        array<bool> solid;
    }
    shared class EndpointGroupQueries { array<Vector> cells; }
    shared class EndpointGroupPlan {
        uint group_count = 0;
        array<GeneratedEndpoint> endpoints;
    }
    shared class SignageInput {
        Item item;
        array<GeneratedEndpoint> endpoints;
        array<string> incoming_channels;
    }
    shared class SignageQuad { array<Vector> vertices; int texture_index = 0; }
    shared class SignagePlan { array<SignageQuad> signs; }
    shared class CorridorMount {
        int mode = 0, direction = 0, attachment = 0;
    }
    shared class InstanceInput {
        string channel;
        array<Field> activate, deactivate;
    }
    shared class InstanceParameters { array<Field> values; }
    shared class Definition {
        string subtype_property, target_name, native_role, map_service_role;
        uint render_color = 0xffffffff;
        int handle = 0, facing = 0, initial_facing = -1;
        int preview_handle_state = -1;
        uint invalid_surfaces = 0;
        bool can_anchor_on_barriers = false, can_anchor_on_fields = false;
        bool deletable = true, copyable = true, pseudo_handle = false, occupies_voxel = true;
        bool subdivides_mounting_surface = false;
        Vector export_offset;
        array<Variant> variants;
        array<Voxel> voxels;
        array<EmbeddedSolid> embedded_solids;
        array<ConnectionPoint> connection_points;
        array<CorridorMount> corridor_mounts;
        array<InstanceInput> instance_inputs;
        array<string> input_channels, output_channels;
        array<Field> input_source_channels;
        array<string> hidden_properties;
        array<Field> property_effects;
    }
    shared class PropertyMenuInput { Item item; string property, previous, accepted; }
    shared class PropertyMenuPlan { bool enabled = true; string feedback = "none", control; }
    shared class RelationshipInput { string source_type, target_type; }
    shared class RelationshipPlan {
        bool valid = false, owns_target = false, target_follows_source_settling = false;
        uint maximum_outgoing = 0, maximum_incoming = 0;
    }
    shared class SourceFace {
        int identity = 0;
        string material;
        Vector center, plane_center, normal;
        array<Vector> points, vertices;
    }
    shared class SourceSolid {
        int identity = 0;
        string group;
        array<SourceFace> faces;
        array<Vector> vertices;
    }
    shared class SourceMarker {
        string class_name, group;
        Vector position;
        array<Field> fields;
        array<EntityOutput> outputs;
        array<int> solids;
        string field(const string &in name, const string &in fallback = "") const {
            for (uint i = 0; i < fields.length(); ++i)
                if (fields[i].name == name) return fields[i].value;
            return fallback;
        }
    }
    shared class SourceTemplate {
        string resource;
        array<SourceSolid> solids;
        array<SourceSolid> collision_solids;
        array<SourceMarker> markers;
    }
    shared class ResourceRequests { array<string> resources; }
    shared class ProfileTimerValue {
        string timer, value;
    }
    shared class ProfileTimerValueMap {
        string key, scalar_value;
        bool is_configured = false, is_map = false;
        array<ProfileTimerValue> values;
    }
    shared class ProfileOptionQueries {
        array<string> keys, timer_value_maps;
    }
    shared class SurfaceProbe {
        Vector position, normal;
        bool require_plain_terrain = false, include_owners = false;
    }
    shared class SurfaceProbes { array<SurfaceProbe> probes; }
    shared class SurfaceFact {
        bool exists = false, white = false;
        array<uint> owners;
    }
    shared class EntityOutput {
        string event, target, input, parameter;
        double delay = 0;
        int fire_count = -1;
    }
    shared class PointEntity {
        string class_name, target, shared_key;
        Vector origin, forward, normal;
        array<Field> fields;
        array<EntityOutput> outputs;
        PointEntity() { forward = Vector(1, 0, 0); normal = Vector(0, 0, 1); }
    }
    shared class PointEntities { string diagnostic; array<PointEntity> entities; }
    shared class SpawnInput { string target; Vector origin, angles; }
    shared class SpawnContribution {
        bool present = false;
        string variant;
        double floor_offset = 20;
        array<Field> fields;
        array<EntityOutput> spawned_outputs, completion_outputs, standalone_outputs, template_outputs;
        array<Field> template_fields;
        array<string> required_resources;
    }
    // Export query coordinates and returned bounds are unphased world units.
    // Adapters apply the owning item's phase once when querying map snapshots.
    shared class FieldSpans { array<FieldSpan> spans; }
    // export_spatial_queries(ExportInput), before export_volume_queries and export_plan.
    // field_spans requires export_field_spans(OccupancyInput); logic_origin requires authored air.
    shared class SpatialQueries {
        bool field_spans = false, logic_origin = false, item_field_spans = false;
        bool item_relationships = false;
        array<string> item_types;
        bool has_item_bounds = false;
        Vector item_minimum, item_maximum;
    }
    shared class VolumeRunQuery {
        Vector minimum, maximum, sample_offset;
        string medium, classification;
    }
    shared class VolumeQueries {
        array<Vector> volume_points;
        array<VolumeRunQuery> volume_runs;
    }
    // Facts retain request order. Presence: present, empty, void, unresolved.
    // Medium identifiers and classification tags are declared by packages.
    shared class VolumePointFact {
        string presence = "unresolved", medium, classification;
    }
    shared class VolumeRunFact {
        // Missing volume capability and unresolved samples are not known-empty runs.
        bool resolved = false;
        array<Region> runs;
    }
    shared class ContentQueries {
        bool corridors = false;
        array<string> features;
        array<string> selections;
    }
    shared enum SelectedContentAvailability {
        SELECTED_CONTENT_UNAVAILABLE = 0,
        SELECTED_CONTENT_ABSENT = 1,
        SELECTED_CONTENT_AVAILABLE = 2
    }
    shared class ContentAnchor {
        string identity;
        Vector position, rotation_degrees;
    }
    shared class ContentFlag { string name; bool value = false; }
    shared class ContentScalar { string name; double value = 0; }
    shared class ContentScene {
        string identity, resource, diagnostic;
        bool is_available = false;
        Vector origin;
        array<ContentAnchor> anchors;
        array<ContentFlag> flags;
        array<ContentScalar> scalars;
    }
    shared class SelectedContent {
        string category, identity, diagnostic;
        SelectedContentAvailability availability = SELECTED_CONTENT_UNAVAILABLE;
        array<ContentScene> scenes;
    }
    shared class ContentOption {
        string id, fixup, selected, default_value;
        bool has_definition = false, has_configured_value = false, used_fallback = false;
        bool is_global = false, is_corridor_specific = false;
        string configured_value;
        int resolution = 0;
        array<string> values;
    }
    shared class CorridorCandidate {
        string instance, configuration_source, event_family, event_overlay;
        bool legacy = false, conflicting_options = false;
        array<Field> fixups;
        array<ContentOption> options;
    }
    shared class CorridorGroup {
        string mode, direction, attachment;
        array<CorridorCandidate> candidates;
    }
    shared class ContentSnapshot {
        string style;
        uint64 layout_seed = 0;
        array<CorridorGroup> corridors;
        array<Field> features;
        array<SelectedContent> selections;
    }
    shared class AuthoredSpatialMarker {
        string kind;
        Vector position, normal;
        int phase_x = 0, phase_y = 0, phase_z = 0;
    }
    shared class AuthoredMarkerQueries {
        array<string> kinds;
        bool has_bounds = false;
        Vector minimum, maximum;
    }
    shared class MapFogSelection {
        string primary_color, start, end;
    }
    shared class ExportInput {
        Item item, partner;
        array<Item> related, partner_related;
        string target;
        Vector origin, chamber_origin, chamber_size, chamber_world_size;
        array<Vector> embedded_voxels;
        array<OccupancyFact> occupied_voxels;
        array<string> incoming_channels, outgoing_channels;
        array<Field> options;
        array<ProfileTimerValueMap> timer_value_maps;
        array<SourceTemplate> templates;
        array<SurfaceFact> surfaces;
        array<GeneratedEndpoint> endpoints;
        SpawnContribution spawn_contribution;
        bool has_routed_endpoints = false, should_spawn_players = false;
        bool backing_face_is_portalable = false;
        array<FieldSpan> field_spans;
        array<SpatialItem> spatial_items;
        bool authored_markers_ready = false;
        array<AuthoredSpatialMarker> authored_markers;
        array<TerrainCellFact> terrain_facts;
        Vector logic_origin; // Final map-world origin for shared entities, not item-phased geometry.
        array<VolumePointFact> volume_points;
        array<VolumeRunFact> volume_runs;
        ContentSnapshot content;
        string entity_variant;
        bool has_map_fog = false;
        MapFogSelection map_fog;
    }
    shared class ExportRelationshipInput {
        string relationship, source_type, target_type;
    }
    shared class TextureRequest {
        int face = 0;
        Vector position, normal;
        // Empty special selects Normal; otherwise "behind" or ordinary "edge".
        string palette, tile_size, special;
        bool upright = true, preserve_recipe = false;
    }
    shared class PatternRequest { array<int> faces; Vector position, normal; }
    shared class SurfaceClaim { int axis = 0; Vector minimum, maximum; }
    // Nonempty cardinal rectangles; color patches accept black or white.
    shared class SurfacePatch { Vector minimum, maximum, normal; string color; }
    // export_tile_queries(ExportInput) is captured at build; finish_tile_queries(FinalTileInput)
    // returns FinalTileEdits against the final surface snapshot, before serialization.
    shared class FinalTileProbe { Vector position, normal; }
    shared class FinalTilePatternQuery {
        // Sixteen probe indices in positive world-tangent u * 4 + v order.
        array<uint> probe_indices;
        bool is_wall = false;
    }
    shared class FinalTilePatternRectangle {
        Vector minimum_quarter, maximum_quarter;
        string kind, tile_size;
    }
    shared class FinalTilePattern { array<FinalTilePatternRectangle> rectangles; }
    // Order matches Python Random.shuffle over indices for this exact instance seed.
    shared class InstanceRandomPermutationRequest {
        string purpose, seed_text, target_name;
        Vector origin;
        uint count = 0;
    }
    shared class InstanceRandomPermutation { array<uint> indices; }
    shared class FinalOverlayTransferFace {
        array<Vector> plane_points, vertices;
    }
    shared class FinalOverlaySourceProbe {
        Vector minimum, maximum, normal;
        // Optional target faces retain authored TemplateBrush planes without replacing their UV mappings.
        array<FinalOverlayTransferFace> transfer_target_faces;
    }
    shared class FinalTileEntitySourceProbe { Vector anchor, normal; }
    shared class FinalTileQueries {
        array<FinalTilePatternQuery> patterns;
        // Returned unchanged to the completion capability for item-local routing.
        string purpose;
        array<FinalTileProbe> probes;
        // Unphased world positions; the bridge applies the owner phase and excludes its geometry.
        array<Vector> terrain_blocks;
        array<InstanceRandomPermutationRequest> random_permutations;
        array<FinalOverlaySourceProbe> overlay_source_probes;
        array<FinalTileEntitySourceProbe> tile_entity_source_probes;
        bool overlays_enabled = true;
    }
    // Positions are final world coordinates; the caller applies its grid phase once.
    shared class SurfaceQueries {
        array<Vector> terrain_blocks;
        array<FinalTileProbe> source_tiles;
    }
    shared class SourceSurfaceFact { array<string> kinds; }
    shared class FinalTileFace {
        uint owner = 0;
        uint64 brush = 0, side = 0;
        bool is_terrain = false, has_source_variant = false;
        int source_variant = 0, axis = 0, sign = 1;
        double plane = 0;
        // quarter_cell is a stable face identity in the final lattice, not a local bound.
        Vector minimum, maximum, quarter_cell;
        string kind = "unresolved", material;
    }
    shared class FinalTileFact {
        Vector position, normal;
        // white, white_4x4, black, black_4x4, goo_side_white, goo_side_black,
        // unclassified, nodraw, void, or unresolved; presence and source entry are independent.
        string kind = "unresolved", material;
        bool presence_is_resolved = false, has_source_tile_entry = false;
        array<FinalTileFace> faces;
    }
    shared enum FinalOverlaySourceCollection {
        FINAL_OVERLAY_ITEM_OVERLAYS = 0,
        FINAL_OVERLAY_ITEM_ENTITIES = 1
    }
    shared class FinalOverlaySourceReference {
        uint owner_identity = 0, source_index = 0;
        FinalOverlaySourceCollection collection = FINAL_OVERLAY_ITEM_OVERLAYS;
        int phase_x = 0, phase_y = 0, phase_z = 0;
    }
    shared class FinalOverlaySourceResult {
        bool is_complete = true;
        array<FinalOverlaySourceReference> sources;
    }
    shared class PlacementHelperSource {
        bool is_present = false;
        Vector forward, up;
        bool force_placement = false, snap_to_helper_angles = false;
        double radius = 0;
    }
    shared class FinalTileEntitySourceReference {
        uint owner_identity = 0, instance_entity_index = 0, source_entity_index = 0;
        int phase_x = 0, phase_y = 0, phase_z = 0;
        Vector source_anchor, source_normal;
        PlacementHelperSource placement_helper;
    }
    shared class FinalTileEntitySourceResult {
        bool is_complete = true;
        array<FinalTileEntitySourceReference> sources;
    }
    shared class FinalTileGeneratedFaceReference {
        uint geometry_edit_index = 0, brush_index = 0, side_index = 0;
    }
    shared class FinalOverlayTransfer {
        uint source_probe_index = 0, source_index = 0;
        array<FinalTileGeneratedFaceReference> target_faces;
        bool transfer_probe_target_faces = false;
    }
    // Rotation columns map source-world directions into target-world directions.
    // The bridge accepts only right-handed cardinal orthonormal bases.
    shared class FinalTileEntityTransfer {
        uint source_probe_index = 0, source_index = 0;
        Vector target_anchor, target_normal, rotation_x = Vector(1, 0, 0),
               rotation_y = Vector(0, 1, 0), rotation_z = Vector(0, 0, 1);
    }
    shared class FinalTileEntitySourceIndex {
        uint source_probe_index = 0, source_index = 0;
    }
    // Consume unnamed authored placement modifiers without I/O and create or
    // update one helper owned by this item. Selected settings are retained;
    // pose is unphased. Named/connected runtime helpers fail rather than lose I/O.
    shared class FinalPlacementHelperEdit {
        array<FinalTileEntitySourceIndex> sources;
        uint selected_source_index = 0;
        string target, parent_target, attach_target;
        Vector origin, forward, up;
    }
    shared class FinalTileTextureAxis {
        Vector direction;
        double offset = 0, scale = 1;
    }
    shared class FinalTileTemplateSide {
        array<Vector> plane_points;
        string material;
        FinalTileTextureAxis u_axis, v_axis;
        double rotation = 0;
        int lightmap_scale = 16;
        uint smoothing_groups = 0;
    }
    shared class FinalTileTemplateGroup {
        string id;
        array<FinalTileTemplateSide> sides;
    }
    shared enum FinalTileMaterialKind {
        FINAL_TILE_FIXED_MATERIAL = 0,
        FINAL_TILE_NORMAL_TILE_MATERIAL = 1,
        FINAL_TILE_PANEL_BACKING_MATERIAL = 2,
        FINAL_TILE_PANEL_EDGE_MATERIAL = 3
    }
    // Sample positions are unphased map-world coordinates; the bridge applies the owning item's phase once.
    shared class FinalTileMaterial {
        FinalTileMaterialKind kind = FINAL_TILE_FIXED_MATERIAL;
        string material, palette, tile_size;
        Vector sample_position, sample_normal;
    }
    shared enum FinalTileBrushTileKind {
        FINAL_TILE_NO_TILE = 0,
        FINAL_TILE_WHITE = 1,
        FINAL_TILE_BLACK = 2,
        FINAL_TILE_WHITE_4X4 = 3,
        FINAL_TILE_BLACK_4X4 = 4,
        FINAL_TILE_WHITE_GOO_SIDE = 5,
        FINAL_TILE_BLACK_GOO_SIDE = 6,
        FINAL_TILE_UNCLASSIFIED = 7,
        FINAL_TILE_NODRAW = 8
    }
    shared class FinalTileBrushSide {
        array<Vector> plane_points;
        FinalTileTextureAxis u_axis, v_axis;
        FinalTileMaterial material;
        double rotation = 0;
        int lightmap_scale = 16;
        uint smoothing_groups = 0;
        bool is_editable_tile = false;
        FinalTileBrushTileKind tile_surface_kind = FINAL_TILE_NO_TILE;
    }
    shared enum FinalTileBrushDestination {
        FINAL_TILE_WORLD_BRUSH = 0,
        FINAL_TILE_ENTITY_BRUSH = 1,
        FINAL_TILE_DETAIL_BRUSH = 2
    }
    shared class FinalTileBrush {
        FinalTileBrushDestination destination = FINAL_TILE_WORLD_BRUSH;
        string entity_target;
        uint collision_contents = 1;
        array<FinalTileBrushSide> sides;
    }
    // References identify a queried brush owned by this item and its exact collision source.
    shared class FinalTileSourceBrush {
        uint owner = 0;
        uint64 brush = 0;
    }
    shared class FinalTileGeometryEdit {
        array<FinalTileSourceBrush> removed_source_brushes;
        array<FinalTileBrush> added_brushes;
    }
    shared class FinalTerrainBlockFact {
        string kind = "unresolved";
        // Emitted Source128 media, not raw editor field kinds.
        string volume_presence = "unresolved", medium, classification;
    }
    shared class FinalTileInput {
        array<FinalTilePattern> patterns;
        Item item;
        string purpose;
        // The owning instance target and unphased map-world export origin.
        string target;
        Vector origin;
        array<SourceTemplate> templates;
        bool is_surface_ownership_validated = false;
        bool overlays_enabled = true;
        bool has_tiling_template = false;
        uint entity_count = 0;
        string tiling_template_id;
        array<FinalTileFact> tiles;
        array<FinalTerrainBlockFact> terrain_blocks;
        array<FinalOverlaySourceResult> overlay_source_results;
        array<FinalTileEntitySourceResult> tile_entity_source_results;
        array<FinalTileTemplateGroup> tiling_template_groups;
        array<InstanceRandomPermutation> random_permutations;
    }
    // Edits address the original entity order. Removal and translation are mutually exclusive.
    shared class FinalTileEntityEdit {
        uint entity_index = 0;
        bool remove = false;
        Vector translation;
    }
    shared class Overlay {
        string material;
        Vector center, normal, forward, dimensions;
        double start_v = 0, end_v = 1;
    }
    // Recolor an already planned authored Normal texture request before it is sampled.
    // The face identity must select exactly one request in the owning item's plan.
    shared class FinalTileTextureColorEdit {
        int face = 0;
        string color;
    }
    // Material-only Normal override on a full source-voxel face. Does not change tile grouping.
    shared class SurfaceTexturePatch {
        Vector minimum, maximum, normal;
        string tile_size;
        // Optional authored scaling-template face, mounted with the owning item.
        string template_resource;
        int template_face = 0;
        Vector template_origin, template_forward, template_normal;
    }
    shared class SurfaceCompetitors { SurfaceClaim region; array<uint> owners; }
    shared class AuthoredFaceMaterial { int face = 0; string material; }
    shared class TemplateBrush {
        string resource, entity_target;
        Vector origin, forward, normal;
        array<int> solids;
        array<TextureRequest> textures;
        array<PatternRequest> patterns;
        array<SurfaceCompetitors> competitors;
        array<AuthoredFaceMaterial> face_materials;
        array<int> realign_faces;
        bool detail = false;
    }
    shared class FinalTileEdits {
        string diagnostic;
        // Unphased world-unit volumes applied after source sampling, atomically with these edits.
        // Initial ExportPlan cutouts retain their earlier timing.
        array<Region> cutouts;
        array<SurfacePatch> nodraw_patches, color_patches, removal_patches;
        array<SurfaceClaim> claims;
        array<Overlay> overlays;
        array<FinalTileEntityEdit> entity_edits;
        // Geometry, collision, source removal, and the other edits commit as one validated plan update.
        array<FinalTileGeometryEdit> geometry_edits;
        // Append selected source brushes after sampling, before texture resolution.
        array<TemplateBrush> authored_brushes;
        array<FinalTileTextureColorEdit> texture_color_edits;
        array<SurfaceTexturePatch> texture_patches;
        array<FinalOverlayTransfer> overlay_transfers;
        array<FinalTileEntityTransfer> tile_entity_transfers;
        array<FinalPlacementHelperEdit> placement_helper_edits;
        array<string> resolved_evidence;
    }
    shared class SurfaceSlab {
        Vector center, forward, normal;
        double half_width = 0, half_height = 0, depth = 0;
        // Empty other_faces_material reuses material on the back and four edges.
        string material, other_faces_material;
        bool has_texture_projection = false;
        Vector texture_origin, texture_u, texture_v;
        double texture_u_offset = 0, texture_v_offset = 0, texture_scale = 0.25;
    }
    shared class Plane { Vector normal; double distance = 0; }
    shared class CollisionShape {
        Vector minimum, maximum;
        uint contents = 0;
        bool convex = false;
        array<Plane> planes;
        string tag;
    }
    shared class CollisionSource {
        Vector origin, forward, normal;
        array<CollisionShape> shapes;
    }
    shared class CollisionQuery { uint contents = 0; }
    shared class CollisionGap { uint owner = 0; string item_type; }
    shared class CollisionValidationInput {
        bool has_shapes = false;
        array<CollisionGap> gaps;
        array<uint> overlaps;
    }
    shared class EvidencePlan { array<string> required_evidence; }
    shared class BackingFace { Vector voxel, normal; }
    shared class TilePatternPatch { Vector minimum, maximum, normal; string pattern; }
    shared class SignalAction {
        string target, input, parameter;
        double delay = 0;
    }
    // Numeric values match the native ItemTimerControls mode enum.
    shared enum TimerControlMode {
        TIMER_CONTROL_START = 0,
        TIMER_CONTROL_COUNT_UP = 1,
        TIMER_CONTROL_COUNT_DOWN = 2,
        TIMER_CONTROL_STOP = 3,
        TIMER_CONTROL_RESET_EMPTY = 4,
        TIMER_CONTROL_RESET_FULL = 5
    }
    shared class TimerControlSource {
        string emitter, output;
        double delay_seconds = 0;
        int times_to_fire = -1;
    }
    shared class TimerControlCommand {
        TimerControlSource source;
        TimerControlMode mode = TIMER_CONTROL_START;
        double delay_seconds = 0, fade_seconds = 0;
    }
    shared class TimerCompletionAction {
        string target, input, parameter;
        double delay_seconds = 0;
    }
    shared class TimerControls {
        double duration_seconds = 0;
        array<TimerControlCommand> commands;
        // Sound identity and captions remain catalog configuration; these fields control placement and forcing.
        bool has_sound_origin = false;
        Vector sound_origin;
        bool force_sound = false;
        // The native timer relay emits completion actions in array order.
        array<TimerCompletionAction> completion_actions;
    }
    shared class LockCommands {
        bool enabled = false, has_timer = false;
        array<SignalAction> lock, unlock;
    }
    shared class TileEntitySource {
        string resource, class_name;
        Vector anchor, normal;
    }
    shared class EntranceEvent {
        bool enabled = false;
        string source, overlay;
        array<Field> fixups;
    }
    shared class PaintChoice { int kind = 0; string variant; }
    shared class MapSpawnInput { string target, input; }
    shared class TemplateApplication {
        string resource;
        array<string> groups;
        Vector origin, angles, offset, rotation;
        array<Field> material_replacements, texture_sources;
        bool replace_source_sheet = false, clear_source_sheet = false, colorpickers = false;
    }
    shared class ExportPlan {
        string diagnostic;
        bool embedded = true, lock_feedback = false;
        bool requires_paintmap = false;
        bool needs_map_start_templates = false;
        array<int> paint_kinds;
        bool has_timer_controls = false;
        TimerControls timer_controls;
        array<TileEntitySource> tile_entity_sources;
        array<string> overlay_free_sources;
        string feedback_target, feedback_event;
        LockCommands locking;
        array<TemplateBrush> brushes;
        array<SurfaceClaim> claims;
        array<SurfaceClaim> complete_regions;
        array<Region> cutouts;
        array<SurfaceSlab> slabs;
        array<CollisionSource> collision_sources;
        int known_collision_contents = -1;
        int known_collision_reservation_contents = -1;
        array<string> required_evidence;
        array<BackingFace> backing_faces;
        array<SurfacePatch> nodraw_patches;
        array<SurfacePatch> removal_patches;
        array<TilePatternPatch> tile_patches;
        array<string> required_resources;
        array<Overlay> overlays;
        EntranceEvent entrance_event;
        array<PaintChoice> paint_choices;
        array<MapSpawnInput> map_spawn_inputs;
        // World-unit template markers are phased by the owning item during export assembly.
        array<AuthoredSpatialMarker> authored_spatial_markers;
        array<TemplateApplication> template_applications;
    }
    shared class FeaturePlan { array<string> features; }
    shared class SignalRoutingPlan {
        string output_affinity = "DEFAULT";
        string input_a, input_b;
        string default_affinity = "A";
    }
    shared class TextureSample {
        uint brush = 0;
        int face = 0;
        bool selected = false, upright = true;
        string material;
    }
    shared class SurfaceCoverageFact { uint owner = 0; bool absent = false; }
    shared class SurfaceFinishInput {
        array<TextureSample> samples;
        array<SurfaceCoverageFact> coverage;
        bool source_layout_complete = false;
        array<string> terrain_blocks;
        array<SourceSurfaceFact> source_tiles;
    }
    shared class SurfaceFinish {
        string diagnostic;
        array<TextureSample> materials;
        array<string> required_evidence;
        array<string> resolved_evidence;
    }
}

namespace editor {
    // Field-region bounds are half-open storage-cell coordinates; later explicit
    // cells can override regions. Rays sample the authoritative field at their
    // start and return the voxel immediately before the first solid cell along
    // the declared cardinal direction. The exterior is solid.
    shared class EmissionFieldRegion {
        Vector minimum, maximum;
        string id;
        int value = 0;
        int texture_index = -1;
        uint tint = 0;
        double height = 1, inset = 0;
        bool omit_ceiling = false;
    }
    shared class EmissionRay { Vector start, direction; }
    shared class TerrainEmissionRays { string diagnostic; array<EmissionRay> rays; }
    shared class EmissionRayResult {
        Vector start, end;
        string field_id;
        int field_value = 0;
    }
    shared class VolumeEmissionInput {
        Item item;
        string style;
        array<Item> items;
        int storage_units = 128;
        array<EmissionFieldRegion> regions;
        array<EmissionRayResult> ray_results;
    }
    shared class EmissionPrism {
        Vector minimum, maximum;
        string medium;
        int units = 128;
        bool has_surface = true;
    }
    // Half-open, already phased cells in actual emitted-brush order.
    shared class EmissionSampleRegion {
        Vector minimum, maximum;
        string medium, classification;
        int units = 128;
    }
    shared class VolumeEmissionPlan {
        string diagnostic;
        array<string> features;
        array<EmissionPrism> prisms;
        array<EmissionSampleRegion> samples;
    }
    // Axis-aligned boxes use unphased world units. The first face is +Z,
    // followed by -Z and the four walls in native trigger-brush order.
    shared class ExportBox {
        Vector minimum, maximum;
        int emission_units = 128;
        bool has_surface = true;
        int entity = -1;
        array<string> materials;
        string top_uaxis, top_vaxis;
        int top_mapping_mode = 0;
        bool keep_default_axes = true, declare_noneditable = false;
    }
    shared class ExportBoxEntity {
        string class_name;
        Vector origin;
        array<Field> fields;
        array<EntityOutput> outputs;
    }
    shared class VolumeExportInput {
        Item item;
        string style;
        array<EmissionPrism> prisms;
    }
    shared class VolumeExportPlan {
        string diagnostic;
        array<ExportBox> boxes;
        array<ExportBoxEntity> entities;
        array<string> required_resources, required_evidence;
        int known_collision_contents = -1;
    }
    // Source sides retain all 16 quarter samples and each originating face.
    shared class SourceSideQuarter {
        Vector quarter_cell;
        bool presence_is_resolved = false, has_source_tile_entry = false;
        array<FinalTileFace> faces;
    }
    shared class SourceSideFact {
        Vector source_cell, normal;
        bool is_resolved = false, has_source_tile_entry = false;
        array<SourceSideQuarter> quarters;
    }
    shared class FloatPairRandomRequest {
        string purpose;
        double first = 0, second = 0;
        array<int> lower, upper;
    }
    shared class FloatPairRandomRequests { array<FloatPairRandomRequest> requests; }
    shared class FloatPairRandomFact { array<int> values; }
    shared class OverlayRegion { Vector minimum, maximum; }
    shared class DetailedOverlay {
        string material;
        Vector origin, normal, basis_u, basis_v;
        array<Vector> uv;
        double start_u = 0, end_u = 0, start_v = 0, end_v = 0;
        int face = 0, fade_min_distance = -1;
        array<OverlayRegion> regions;
    }
    shared class VolumeOverlayInput {
        Item item;
        Vector origin;
        array<SourceTemplate> templates;
        array<ExportBox> boxes;
        array<SourceSideFact> sides;
        array<FloatPairRandomFact> random;
    }
    shared class VolumeOverlayPlan {
        string diagnostic;
        array<DetailedOverlay> overlays;
        array<string> required_resources, resolved_evidence;
    }
}
