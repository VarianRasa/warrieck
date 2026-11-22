import 'package:flutter/material.dart';

class TimePicker extends StatelessWidget {
  final List<int> options;
  final int selectedValue;
  final ValueChanged<int> onSelectedItemChanged;
  final String label;
  final bool enabled;

  const TimePicker({
    super.key,
    required this.options,
    required this.selectedValue,
    required this.onSelectedItemChanged,
    required this.label,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) {
      return InputDecorator(
        decoration: InputDecoration(labelText: label, enabled: false),
        child: Text('No options available'),
      );
    }

    final safeSelectedValue = options.contains(selectedValue)
        ? selectedValue
        : options.first;

    return DropdownMenu<int>(
      key: ValueKey('$label-$safeSelectedValue'),
      enabled: enabled,
      expandedInsets: EdgeInsets.zero,
      initialSelection: safeSelectedValue,
      label: Text(label),
      menuHeight: 320,
      dropdownMenuEntries: options
          .map(
            (value) =>
                DropdownMenuEntry<int>(value: value, label: value.toString()),
          )
          .toList(),
      onSelected: (value) {
        if (value != null) {
          onSelectedItemChanged(value);
        }
      },
    );
  }
}
