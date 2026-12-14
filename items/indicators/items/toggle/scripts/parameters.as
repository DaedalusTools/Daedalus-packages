namespace indicators {
editor::InstanceParameters toggle_parameters(const editor::Item &in item) {
        editor::InstanceParameters result;
        result.values.insertLast(editor::Field("$indicator_name", item.property("IndicatorName")));
        return result;
    }
}
