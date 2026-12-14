namespace logic_gate {
    enum CollisionContentMask {
        CONTENT_SOLID = 1,
        CONTENT_GLASS = 8,
        CONTENT_SOLID_AND_GLASS = CONTENT_SOLID | CONTENT_GLASS
    }

    enum ExportConstants {
        OPERATION_AND = 0,
        OPERATION_OR = 1,
        OPERATION_NOT = 2,
        INVALID_OPERATION = -1,
        MAXIMUM_COUNTER_INPUTS = 2147483647,
        KNOWN_COLLISION_CONTENTS = CONTENT_SOLID_AND_GLASS,
        COUNTER_MINIMUM = 0,
        COUNTER_START_VALUE = 0,
        COUNTER_ENABLED = 0,
        RELAY_SPAWNFLAGS = 0,
        RELAY_ENABLED = 0,
        NOR_STARTUP_SPAWNFLAGS = 1,
        NOR_STARTUP_FIRE_COUNT = 1,
        SINGLE_FIRE_COUNT = 1,
        UNLIMITED_FIRE_COUNT = -1
    }

    string standard_channel() {
        return "CONNECTION_STANDARD";
    }

    double inverted_startup_delay_seconds() {
        return 0.1;
    }

    bool has_standard_channels(const array<string> &in channels) {
        for (uint index = 0; index < channels.length(); ++index)
            if (channels[index] != standard_channel())
                return false;
        return true;
    }

    int operation_from_value(const string &in value) {
        if (value == "AND") return OPERATION_AND;
        if (value == "OR") return OPERATION_OR;
        if (value == "NOT") return OPERATION_NOT;
        return INVALID_OPERATION;
    }

    int selected_operation(const editor::Item &in item) {
        int operation = operation_from_value(item.property("GateOperation", "AND"));
        if (operation == INVALID_OPERATION || item.subtype < -1 ||
            (item.subtype >= 0 && item.subtype != operation))
            return INVALID_OPERATION;
        return operation;
    }

    string validation_error(const editor::ExportInput &in input) {
        if (input.item.child != "strip" || input.item.type != "logic.strip")
            return "BEE logic gate item type is unsupported.";

        if (selected_operation(input.item) == INVALID_OPERATION)
            return "BEE logic gate saved operation or subtype is invalid.";
        if (!has_standard_channels(input.incoming_channels) || !has_standard_channels(input.outgoing_channels))
            return "BEE logic gate supports standard signal connections only.";
        if (input.incoming_channels.length() > MAXIMUM_COUNTER_INPUTS)
            return "BEE logic gate fan-in exceeds the supported counter range.";
        return "";
    }

    editor::ExportPlan export_plan(const editor::ExportInput &in input) {
        editor::ExportPlan result;
        result.embedded = false;
        result.known_collision_contents = KNOWN_COLLISION_CONTENTS;
        result.diagnostic = validation_error(input);
        return result;
    }

    string nor_target(const editor::ExportInput &in input) {
        return "@daedalus_logic_nor_" + input.item.identity;
    }

    EntityDraft@ create_input_entity(EntityBuilder@ builder, const editor::ExportInput &in input,
                                     uint incoming_count) {
        if (incoming_count == 1) {
            EntityDraft@ relay = builder.create("logic_relay", input.target,
                                                input.origin.x, input.origin.y, input.origin.z);
            relay.keyvalue("spawnflags", "" + RELAY_SPAWNFLAGS);
            relay.keyvalue("StartDisabled", "" + RELAY_ENABLED);
            return relay;
        }

        EntityDraft@ counter = builder.create("math_counter", input.target,
                                              input.origin.x, input.origin.y, input.origin.z);
        counter.keyvalue("min", "" + COUNTER_MINIMUM);
        counter.keyvalue("max", "" + incoming_count);
        counter.keyvalue("startvalue", "" + COUNTER_START_VALUE);
        counter.keyvalue("StartDisabled", "" + COUNTER_ENABLED);
        counter.output("OnUser2", "!self", "Add", "1", 0, UNLIMITED_FIRE_COUNT);
        counter.output("OnUser1", "!self", "Subtract", "1", 0, UNLIMITED_FIRE_COUNT);
        return counter;
    }

    void add_inverted_input_outputs(EntityDraft@ input, const string &in output_target,
                                    uint incoming_count, bool has_outputs) {
        const string on_event = incoming_count == 1 ? "OnUser2" : "OnChangedFromMin";
        const string off_event = incoming_count == 1 ? "OnUser1" : "OnHitMin";
        const double delay = has_outputs ? inverted_startup_delay_seconds() : 0;
        input.output(on_event, output_target, "FireUser1", "", delay, UNLIMITED_FIRE_COUNT);
        input.output(on_event, output_target, "Disable", "", delay, SINGLE_FIRE_COUNT);
        input.output(off_event, output_target, "FireUser2", "", delay, UNLIMITED_FIRE_COUNT);
        input.output(off_event, output_target, "Disable", "", delay, SINGLE_FIRE_COUNT);
    }

    void export_entities(EntityBuilder@ builder, const editor::ExportInput &in input) {
        const string error = validation_error(input);
        if (error != "") {
            builder.reject_export(error);
            return;
        }

        const int operation = selected_operation(input.item);
        const uint incoming_count = input.incoming_channels.length();
        if (incoming_count > 0) {
            EntityDraft@ input_entity = create_input_entity(builder, input, incoming_count);
            if (operation == OPERATION_NOT) {
                string output_target = nor_target(input);
                EntityDraft@ output_relay = builder.create("logic_relay", output_target,
                                                           input.origin.x, input.origin.y, input.origin.z);
                output_relay.keyvalue("spawnflags", "" + RELAY_SPAWNFLAGS);
                output_relay.keyvalue("StartDisabled", "" + RELAY_ENABLED);
                output_relay.output("OnTrigger", "!self", "FireUser2", "", 0, SINGLE_FIRE_COUNT);
                output_relay.output("OnSpawn", "!self", "Trigger", "", inverted_startup_delay_seconds(),
                                    UNLIMITED_FIRE_COUNT);
                add_inverted_input_outputs(input_entity, output_target, incoming_count,
                                           input.outgoing_channels.length() > 0);
            }
        } else if (operation == OPERATION_NOT) {
            EntityDraft@ startup = builder.create("logic_auto", nor_target(input),
                                                  input.origin.x, input.origin.y, input.origin.z);
            startup.keyvalue("spawnflags", "" + NOR_STARTUP_SPAWNFLAGS);
        }
    }

    void export_signals(SignalBuilder@ builder, const editor::ExportInput &in input) {
        if (validation_error(input) != "")
            return;

        builder.declare_output(standard_channel());
        const int operation = selected_operation(input.item);
        const uint incoming_count = input.incoming_channels.length();
        if (incoming_count == 1) {
            builder.bind_input(standard_channel(), true, input.target, "FireUser2");
            builder.bind_input(standard_channel(), false, input.target, "FireUser1");
        } else if (incoming_count > 1) {
            builder.bind_input(standard_channel(), true, input.target, "Add", "1");
            builder.bind_input(standard_channel(), false, input.target, "Subtract", "1");
        }

        if (operation == OPERATION_NOT && incoming_count == 0) {
            builder.bind_output(standard_channel(), true, nor_target(input), "OnMapSpawn", 0,
                                NOR_STARTUP_FIRE_COUNT);
        } else if (operation == OPERATION_NOT && incoming_count > 0) {
            builder.bind_output(standard_channel(), true, nor_target(input), "OnUser2");
            builder.bind_output(standard_channel(), false, nor_target(input), "OnUser1");
        } else if (incoming_count == 1) {
            builder.bind_output(standard_channel(), true, input.target, "OnUser2");
            builder.bind_output(standard_channel(), false, input.target, "OnUser1");
        } else if (incoming_count > 1 && operation == OPERATION_AND) {
            builder.bind_output(standard_channel(), true, input.target, "OnHitMax");
            builder.bind_output(standard_channel(), false, input.target, "OnChangedFromMax");
        } else if (incoming_count > 1) {
            builder.bind_output(standard_channel(), true, input.target, "OnChangedFromMin");
            builder.bind_output(standard_channel(), false, input.target, "OnHitMin");
        }
    }
}
