namespace math {
    import double vector_length(const editor::Vector &in value) from "math";
    import editor::Vector absolute(const editor::Vector &in value) from "math";
}

namespace lifeform_sensor {
    editor::Vector item_origin(const editor::Item &in item) {
        return (item.pose.cell + editor::Vector(0.5, 0.5, 0.5) + item.pose.offset) * 128;
    }

    editor::Vector phase_offset(const editor::Item &in item) {
        return editor::Vector(item.pose.phase_x, item.pose.phase_y, item.pose.phase_z) * 32;
    }

    editor::Vector absolute_item_origin(const editor::Item &in item) {
        return item_origin(item) + phase_offset(item);
    }

    bool option(const editor::ExportInput &in input, const string &in name) {
        for (uint index = 0; index < input.options.length(); ++index)
            if (input.options[index].name == name)
                return input.options[index].value == "1";
        return false;
    }

    editor::Vector span_direction(const editor::FieldSpan &in span) {
        editor::Vector delta = span.maximum - span.minimum;
        return delta * (1.0 / math::vector_length(delta));
    }

    editor::Vector span_midpoint(const editor::FieldSpan &in span) {
        return (span.minimum + span.maximum) * 0.5;
    }

    editor::Vector span_plane(const editor::FieldSpan &in span) {
        return span.up.cross(span_direction(span));
    }

    double span_length(const editor::FieldSpan &in span) {
        editor::Vector delta = span.maximum - span.minimum;
        return math::vector_length(delta);
    }

    void add_box(EntityDraft@ entity, const editor::Vector &in center,
                 const editor::Vector &in dimensions, const string &in material) {
        entity.box(PlacementFrame(), center.x - dimensions.x * 0.5, center.y - dimensions.y * 0.5,
                   center.z - dimensions.z * 0.5, center.x + dimensions.x * 0.5,
                   center.y + dimensions.y * 0.5, center.z + dimensions.z * 0.5, material);
    }

    editor::SpatialItem matching_relay(const editor::ExportInput &in input, bool &out ambiguous) {
        editor::SpatialItem result;
        ambiguous = false;
        for (uint index = 0; index < input.spatial_items.length(); ++index) {
            editor::SpatialItem relay = input.spatial_items[index];
            if (relay.item.type != "logic.fizz_out_relay" ||
                !sensor_matches_relay(relay.item, sensor_spatial_item(input)))
                continue;
            if (result.item.identity != 0) {
                ambiguous = true;
                return editor::SpatialItem();
            }
            result = relay;
        }
        return result;
    }

    editor::SpatialItem sensor_spatial_item(const editor::ExportInput &in input) {
        editor::SpatialItem result;
        result.item = input.item;
        result.field_spans = input.field_spans;
        return result;
    }

    bool sensor_matches_relay(const editor::Item &in relay, const editor::SpatialItem &in sensor) {
        editor::Vector relay_position = absolute_item_origin(relay);
        editor::Vector sensor_position = absolute_item_origin(sensor.item);
        if (relay.pose.normal == sensor.item.pose.normal && relay_position == sensor_position)
            return true;

        for (uint index = 0; index < sensor.field_spans.length(); ++index) {
            editor::FieldSpan span = sensor.field_spans[index];
            editor::Vector phase = phase_offset(sensor.item);
            bool normal_is_positive = sensor.item.pose.normal.x + sensor.item.pose.normal.y +
                                      sensor.item.pose.normal.z > 0;
            editor::Vector near_endpoint = (normal_is_positive ? span.minimum : span.maximum) + phase;
            editor::Vector far_endpoint = (normal_is_positive ? span.maximum : span.minimum) + phase;
            if ((relay.pose.normal == sensor.item.pose.normal && relay_position == near_endpoint) ||
                (relay.pose.normal == sensor.item.pose.normal * -1 && relay_position == far_endpoint))
                return true;
        }
        return false;
    }

    int timer_seconds(const editor::ExportInput &in input) {
        editor::SpatialItem relay;
        bool ambiguous = false;
        relay = matching_relay(input, ambiguous);
        if (ambiguous || relay.item.identity == 0)
            return 0;
        int64 seconds = parseInt(relay.item.property("TimerDelay", "3"));
        return seconds > 0 && seconds <= 30 ? int(seconds) : 0;
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        // Emitter spans and backing geometry use the fizzler's field policies.
        editor::ExportPlan result = fizzler::backing_surfaces(input);
        result.embedded = false;
        if (input.field_spans.length() == 0)
            result.diagnostic = "Lifeform sensor requires resolved opposing emitter mounts.";
        for (uint index = 0; index < input.incoming_channels.length(); ++index)
            if (input.incoming_channels[index] != "CONNECTION_STANDARD")
                result.diagnostic = "Lifeform sensor supports standard signal inputs only.";
        for (uint index = 0; index < input.outgoing_channels.length(); ++index)
            if (input.outgoing_channels[index] != "CONNECTION_BARRIER_ANCHOR_TO_EXTENT")
                result.diagnostic = "Lifeform sensor has no mechanical output signal.";

        bool relay_ambiguous = false;
        matching_relay(input, relay_ambiguous);
        if (relay_ambiguous)
            result.diagnostic = "Lifeform sensor has ambiguous output relay ownership.";

        uint goo_index = 0;
        if (option(input, "VALVE_TEST_ELEM:extendgoobarrier"))
            for (uint index = 0; index < input.field_spans.length(); ++index)
                if (input.field_spans[index].up.z == 1) {
                    if (goo_index >= input.volume_runs.length() || !input.volume_runs[goo_index].resolved)
                        result.diagnostic = "Lifeform sensor goo extension requires resolved emitted goo-top samples.";
                    ++goo_index;
                }

        for (uint index = 0; index < input.field_spans.length(); ++index) {
            editor::FieldSpan span = input.field_spans[index];
            editor::Vector normal = span_direction(span);
            for (int endpoint = 0; endpoint < 2; ++endpoint) {
                editor::CollisionSource source;
                source.origin = endpoint == 0 ? span.minimum : span.maximum;
                source.normal = normal * (endpoint == 0 ? 1 : -1);
                source.forward = span.up.cross(source.normal);
                editor::CollisionShape shape;
                shape.minimum = editor::Vector(-16, -64, 0);
                shape.maximum = editor::Vector(16, 64, 2);
                shape.contents = 129;
                source.shapes.insertLast(shape);
                result.collision_sources.insertLast(source);
            }
        }
        result.known_collision_reservation_contents = 511;
        result.required_resources = {
            resource::engine_path("lifeform_sensor:lifeform_sensor_script"),
            resource::engine_path("lifeform_sensor:lifeform_sensor_sounds")
        };
        return result;
    }

    void append_model(EntityBuilder@ builder, const editor::ExportInput &in input,
                      const editor::Vector &in origin, const editor::Vector &in normal,
                      const editor::Vector &in up, bool enabled) {
        string target = input.target + "-mdl";
        EntityDraft@ model = builder.create("prop_dynamic", target, origin.x, origin.y, origin.z);
        editor::Vector forward = normal.cross(up);
        model.orientation(int(forward.x), int(forward.y), int(forward.z),
                          int(up.x), int(up.y), int(up.z));
        model.keyvalue("model", resource::engine_path("fizzler:fizzler_mdl"));
        model.keyvalue("skin", "0");
        model.keyvalue("solid", "6");
        model.keyvalue("rendercolor", "0 200 200");
        model.keyvalue("defaultanim", enabled ? "idle" : "closeIdle");
        model.keyvalue("drawinfastreflection", "1");
        model.keyvalue("StartDisabled", "0");
    }

    void append_field_brush(EntityDraft@ field, const editor::FieldSpan &in span) {
        editor::Vector direction = span_direction(span);
        editor::Vector plane = span_plane(span);
        editor::Vector dimensions = math::absolute(direction) * span_length(span) +
                                    math::absolute(span.up) * 128 + math::absolute(plane) * 4;
        add_box(field, span_midpoint(span), dimensions, resource::material_name("tool_materials:trigger"));
    }

    void append_goo_brush(EntityDraft@ field, const editor::ExportInput &in input,
                          const editor::FieldSpan &in span,
                          const editor::Region &in run) {
        editor::Vector direction = span_direction(span);
        editor::Vector plane = input.item.pose.forward;
        editor::Vector center = (run.minimum + run.maximum) * 0.5 + span.up * -104;
        editor::Vector dimensions = math::absolute(direction) *
                                    (abs(run.maximum.x - run.minimum.x) +
                                     abs(run.maximum.y - run.minimum.y)) +
                                    math::absolute(span.up) * 80 + math::absolute(plane) * 4;
        add_box(field, center, dimensions, resource::material_name("tool_materials:trigger"));
    }

    uint append_endpoint_beams(EntityBuilder@ builder, const editor::ExportInput &in input,
                               const editor::FieldSpan &in span, bool enabled, uint beam_index) {
        editor::Vector first = span.minimum, last = span.maximum;
        editor::Vector up = span.up;
        for (int offset = -40; offset <= 40; offset += 16) {
            if (offset == 0)
                continue;
            editor::Vector start = first + up * offset;
            editor::Vector end = last + up * offset;
            string beam_target = input.target + "-mdl_beam_" + ("" + (++beam_index));
            string end_target = input.target + "-beam_endpoint_" + ("" + beam_index);
            EntityDraft@ endpoint = builder.create("info_target", end_target, end.x, end.y, end.z);
            EntityDraft@ beam = builder.create("env_beam", beam_target, start.x, start.y, start.z);
            beam.keyvalue("LightningStart", beam_target);
            beam.keyvalue("LightningEnd", end_target);
            beam.keyvalue("texture", resource::material_path("lifeform_sensor:field_material"));
            beam.keyvalue("rendercolor", "0 200 200");
            beam.keyvalue("BoltWidth", "6");
            beam.keyvalue("clipstyle", "0");
            beam.keyvalue("damage", "0");
            beam.keyvalue("radius", "0");
            beam.keyvalue("NoiseAmplitude", "0");
            beam.keyvalue("TextureScroll", "15");
            beam.keyvalue("spawnflags", enabled ? "1" : "0");
        }
        return beam_index;
    }

    void append_io_controller(EntityBuilder@ builder, const editor::ExportInput &in input,
                              const editor::Vector &in origin, bool enabled) {
        EntityDraft@ control = builder.create("logic_relay", input.target + "-io",
                                              origin.x, origin.y, origin.z);
        control.keyvalue("spawnflags", "2");
        control.keyvalue("StartDisabled", "0");
        control.output("OnUser2", input.target + "-field", "Enable", "", 0, -1);
        control.output("OnUser1", input.target + "-field", "Disable", "", 0, -1);
        control.output("OnUser2", input.target + "-mdl", "SetAnimation", "open", 0, -1);
        control.output("OnUser1", input.target + "-mdl", "SetAnimation", "close", 0, -1);
        control.output("OnUser2", input.target + "-mdl_beam_*", "TurnOn", "", 0, -1);
        control.output("OnUser1", input.target + "-mdl_beam_*", "TurnOff", "", 0, -1);
        control.output("OnUser2", input.target + "-mdl", "SetDefaultAnimation", "idle", 0.1, -1);
        control.output("OnUser1", input.target + "-mdl", "SetDefaultAnimation", "closeIdle", 0.1, -1);

        uint count = input.incoming_channels.length();
        if (count > 1) {
            string counter_target = "@daedalus_lifeform_sensor_and_" + input.target;
            EntityDraft@ counter = builder.create("math_counter", counter_target,
                                                  origin.x, origin.y, origin.z);
            counter.keyvalue("min", "0");
            counter.keyvalue("max", "" + count);
            counter.keyvalue("startvalue", "0");
            counter.keyvalue("StartDisabled", "0");
            counter.output("OnHitMax", input.target + "-io", enabled ? "FireUser1" : "FireUser2", "", 0, -1);
            counter.output("OnChangedFromMax", input.target + "-io", enabled ? "FireUser2" : "FireUser1", "", 0, -1);
        }
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        // Crossing/timer behavior is the shipped package script
        // lifeform_sensor/resources/scripts/lifeform_sensor.nut.
        bool enabled = input.item.property("StartEnabled", "1") != "0";
        int seconds = timer_seconds(input);
        string axis = input.item.pose.normal.x != 0 ? "x" :
                      input.item.pose.normal.y != 0 ? "y" : "z";
        editor::Vector origin = input.origin - editor::Vector(64, 64, 64);
        EntityDraft@ field = builder.create("trigger_multiple", input.target + "-field",
                                            origin.x, origin.y, origin.z);
        field.keyvalue("spawnflags", "1");
        field.keyvalue("StartDisabled", enabled ? "0" : "1");
        field.keyvalue("vscripts", resource::vscript_name("lifeform_sensor:lifeform_sensor_script"));
        field.keyvalue("thinkfunction", "Think");
        field.keyvalue("vscript_init_code", "axis <- `" + axis + "`;");
        field.keyvalue("vscript_init_code2", "timer <- " + (seconds > 0 ? "true" : "false") + ";");

        bool ambiguous = false;
        editor::SpatialItem relay = matching_relay(input, ambiguous);
        if (!ambiguous && relay.item.identity != 0) {
            field.output("OnUser2", relay.target, "FireUser2", "", 0, -1);
            field.output("OnUser1", relay.target, "FireUser1", "", 0, -1);
        }

        uint beam_index = 0;
        uint goo_index = 0;
        for (uint index = 0; index < input.field_spans.length(); ++index) {
            editor::FieldSpan span = input.field_spans[index];
            editor::Vector direction = span_direction(span);
            append_field_brush(field, span);
            append_model(builder, input, span.minimum, direction, span.up, enabled);
            append_model(builder, input, span.maximum, direction * -1, span.up, enabled);
            beam_index = append_endpoint_beams(builder, input, span, enabled, beam_index);
            if (option(input, "VALVE_TEST_ELEM:extendgoobarrier") && span.up.z == 1) {
                editor::VolumeRunFact fact = input.volume_runs[goo_index++];
                for (uint run = 0; run < fact.runs.length(); ++run)
                    append_goo_brush(field, input, span, fact.runs[run]);
            }
        }
        append_io_controller(builder, input, origin, enabled);
        if (seconds > 0) {
            string timer_target = input.target + "-timer";
            EntityDraft@ timer = builder.create("logic_relay", timer_target,
                                                origin.x, origin.y, origin.z);
            timer.keyvalue("spawnflags", "0");
            timer.keyvalue("StartDisabled", "0");
            timer.keyvalue("vscript_init_code", "function Precache(){self.PrecacheSoundScript(`Portal.room1_TickTock`);}");
            timer.keyvalue("vscript_init_code2", "function snd(){self.EmitSound(`Portal.room1_TickTock`);}");
            timer.output("OnTrigger", input.target + "-field", "CallScriptFunction", "timer_done",
                         seconds, -1);
            field.output("OnUser2", timer_target, "Trigger", "", 0, -1);
            field.output("OnUser1", timer_target, "CancelPending", "", 0, -1);
            for (int tick = 0; tick < seconds; ++tick) {
                timer.output("OnTrigger", timer_target, "CallScriptFunction", "snd", tick, -1);
                timer.output("OnTrigger", input.target + "-command", "Command",
                             "cc_emit World.RobotNegInteractPitchedUp", tick, -1);
            }
            EntityDraft@ command = builder.create("point_clientcommand", input.target + "-command",
                                                  origin.x, origin.y, origin.z);
            EntityDraft@ tick_pack = builder.create("comp_pack", "", origin.x, origin.y, origin.z);
            tick_pack.keyvalue("sound1", "Portal.room1_TickTock");
        }
        EntityDraft@ pack = builder.create("comp_pack", "", origin.x, origin.y, origin.z);
        pack.keyvalue("sound1", "BEE2.p1.rex_field_activate");
        pack.keyvalue("sound2", "BEE2.p1.rex_field_deactivate");
    }

    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        bool starts_enabled = input.item.property("StartEnabled", "1") != "0";
        uint count = input.incoming_channels.length();
        if (count > 1) {
            string counter_target = "@daedalus_lifeform_sensor_and_" + input.target;
            builder.bind_input("CONNECTION_STANDARD", true, counter_target, "Add", "1");
            builder.bind_input("CONNECTION_STANDARD", false, counter_target, "Subtract", "1");
        } else if (count == 1) {
            builder.bind_input("CONNECTION_STANDARD", true, input.target + "-io",
                               starts_enabled ? "FireUser1" : "FireUser2");
            builder.bind_input("CONNECTION_STANDARD", false, input.target + "-io",
                               starts_enabled ? "FireUser2" : "FireUser1");
        }
    }
}
