import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'state.dart';
import 'theme.dart';

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({
    super.key,
    required AppState super.notifier,
    required super.child,
  });

  static AppState of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader(
    this.title, {
    super.key,
    this.onBack,
    this.trailing,
    this.subtitle,
    this.onSubtitleTap,
    this.tutorialAnchorKey,
  });
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final VoidCallback? onSubtitleTap;
  final Widget? trailing;
  final GlobalKey? tutorialAnchorKey;

  @override
  Widget build(BuildContext context) {
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontFamily: 'Roboto',
            fontSize: 25,
            fontWeight: FontWeight.w700,
            height: 1.12,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13,
            ),
          ),
        ],
      ],
    );
    return Padding(
      key: tutorialAnchorKey,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Row(
        children: [
          if (onBack != null)
            IconButton.filledTonal(
              onPressed: onBack,
              tooltip: 'Go back from $title',
              style: IconButton.styleFrom(
                backgroundColor:
                    Theme.of(context).colorScheme.surfaceContainerHighest,
                foregroundColor: Theme.of(context).colorScheme.onSurface,
              ),
              icon: Icon(Icons.arrow_back_ios_new, size: 17),
            )
          else
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x332E5A27),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Text(
                'L',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onPrimary,
                  fontFamily: 'Georgia',
                  fontSize: 21,
                ),
              ),
            ),
          const SizedBox(width: 14),
          Expanded(
            child:
                onSubtitleTap == null
                    ? titleBlock
                    : InkWell(
                      onTap: onSubtitleTap,
                      borderRadius: BorderRadius.circular(8),
                      child: Tooltip(
                        message: 'Change the search area.',
                        child: titleBlock,
                      ),
                    ),
          ),
          if (trailing != null) trailing!,
          IconButton(
            tooltip: 'Explain the buttons and features on $title',
            onPressed: () => _showFeatureHelp(context, title),
            icon: Icon(
              Icons.help_outline,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      fontSize: 9,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.4,
    ),
  );
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(
    this.title, {
    super.key,
    this.onTap,
    this.action = 'See all',
    this.tutorialAnchorKey,
  });
  final String title;
  final VoidCallback? onTap;
  final String action;
  final GlobalKey? tutorialAnchorKey;
  @override
  Widget build(BuildContext context) => Padding(
    key: tutorialAnchorKey,
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontFamily: 'Roboto',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
        if (onTap != null)
          TextButton(
            onPressed: onTap,
            child: Tooltip(
              message: 'Open the $title section.',
              child: Text(
                action,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.helpText,
    this.color,
  });
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final String? helpText;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final body = Container(
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color ?? Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).dividerColor),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      // Give ListTile descendants their own Material so their selected
      // background and ink effects paint above this card's decoration.
      child: Material(color: Colors.transparent, child: child),
    );
    return onTap == null
        ? body
        : Tooltip(
          message:
              helpText ?? 'Open this card for details and available actions.',
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(20),
              child: body,
            ),
          ),
        );
  }
}

class IconWell extends StatelessWidget {
  const IconWell(this.icon, {super.key, this.color, this.size = 40});
  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final iconColor = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: iconColor.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: iconColor, size: size * .46),
    );
  }
}

class MenuRow extends StatelessWidget {
  const MenuRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.iconColor,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final resolvedIconColor =
        iconColor ?? Theme.of(context).colorScheme.primary;
    return Tooltip(
      message:
          subtitle == null || subtitle!.isEmpty ? title : '$title: $subtitle',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Row(
            children: [
              IconWell(icon, color: resolvedIconColor),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 11,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              trailing ??
                  (onTap == null
                      ? const SizedBox.shrink()
                      : Icon(
                        Icons.chevron_right,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        size: 20,
                      )),
            ],
          ),
        ),
      ),
    );
  }
}

class InfoBanner extends StatelessWidget {
  const InfoBanner(
    this.text, {
    super.key,
    this.icon = Icons.info_outline,
    this.tint,
  });
  final String text;
  final IconData icon;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      color: tint ?? Theme.of(context).colorScheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SeededDataBanner extends StatelessWidget {
  const SeededDataBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (app.apiOnline && app.stores.isNotEmpty) {
      return const SizedBox.shrink();
    }
    if (app.apiOnline) {
      final error = app.catalogLoadError;
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
        child: Column(
          children: [
            InfoBanner(
              error == null
                  ? 'Connected to Firebase but no catalog data yet. Register a store and add products to get started.'
                  : 'Could not load the Firebase catalog. No sample data is being shown.',
              icon: Icons.cloud_outlined,
            ),
            if (error != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: app.refreshCatalog,
                  child: Text('Retry Firebase catalog'),
                ),
              ),
          ],
        ),
      );
    }
    return const Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: InfoBanner(
        'No internet connection.',
        icon: Icons.cloud_off_outlined,
      ),
    );
  }
}

class EmptyNote extends StatelessWidget {
  const EmptyNote(
    this.text, {
    super.key,
    this.icon = Icons.storefront_outlined,
  });
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      child: Column(
        children: [
          IconWell(icon, size: 48, color: appColor(context, champagne)),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class DashTile extends StatelessWidget {
  const DashTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      helpText: '$title. $subtitle. Tap to open this business tool.',
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconWell(icon),
          const Spacer(),
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 11,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class LabeledField extends StatelessWidget {
  const LabeledField(
    this.label,
    this.controller, {
    super.key,
    this.obscure = false,
    this.keyboardType,
    this.maxLines = 1,
    this.maxLength,
  });

  final String label;
  final TextEditingController controller;
  final bool obscure;
  final TextInputType? keyboardType;
  final int maxLines;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(label),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboardType,
          maxLines: obscure ? 1 : maxLines,
          maxLength: maxLength,
          decoration: InputDecoration(
            filled: true,
            fillColor: Theme.of(context).colorScheme.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Theme.of(context).dividerColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Theme.of(context).dividerColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: Theme.of(context).colorScheme.primary,
                width: 1.4,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class CaptureActions extends StatelessWidget {
  const CaptureActions({
    super.key,
    this.onCamera,
    this.onGallery,
    this.extra = const [],
  });
  final VoidCallback? onCamera;
  final VoidCallback? onGallery;
  final List<Widget> extra;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (onCamera != null)
          Tooltip(
            message: 'Open the camera and capture a product photo.',
            child: OutlinedButton.icon(
              onPressed: onCamera,
              icon: Icon(Icons.photo_camera_outlined, size: 18),
              label: Text('Camera'),
            ),
          ),
        if (onGallery != null)
          Tooltip(
            message: 'Choose an existing photo from this device.',
            child: OutlinedButton.icon(
              onPressed: onGallery,
              icon: Icon(Icons.photo_outlined, size: 18),
              label: Text('Gallery'),
            ),
          ),
        ...extra,
      ],
    );
  }
}

/// Password field with a built-in show/hide eye icon toggle.
/// Manages its own visibility state — callers just pass the controller.
class PasswordField extends StatefulWidget {
  const PasswordField(this.label, this.controller, {super.key});

  final String label;
  final TextEditingController controller;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(widget.label),
        const SizedBox(height: 6),
        TextField(
          controller: widget.controller,
          obscureText: !_visible,
          maxLines: 1,
          decoration: InputDecoration(
            filled: true,
            fillColor: Theme.of(context).colorScheme.surface,
            contentPadding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Theme.of(context).dividerColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Theme.of(context).dividerColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: Theme.of(context).colorScheme.primary,
                width: 1.4,
              ),
            ),
            suffixIcon: IconButton(
              onPressed: () => setState(() => _visible = !_visible),
              icon: Icon(
                _visible
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 20,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              tooltip:
                  _visible
                      ? 'Hide the password characters.'
                      : 'Show the password characters.',
            ),
          ),
        ),
      ],
    );
  }
}

class FilterMenu<T> extends StatelessWidget {
  const FilterMenu({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.selectedLabel,
  });

  final String label;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  final String? selectedLabel;

  String get _closedLabel {
    if (selectedLabel != null && selectedLabel!.isNotEmpty) {
      return selectedLabel!;
    }
    return '$value';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 16,
          child: Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              height: 1.2,
            ),
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 44,
          child: Material(
            color: Theme.of(context).colorScheme.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Theme.of(context).dividerColor),
            ),
            child: PopupMenuButton<T>(
              tooltip: 'Filter results by $label.',
              initialValue: value,
              position: PopupMenuPosition.under,
              offset: const Offset(0, 4),
              color: Theme.of(context).colorScheme.surface,
              constraints: const BoxConstraints(maxHeight: 240, minWidth: 168),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Theme.of(context).dividerColor),
              ),
              onSelected: onChanged,
              itemBuilder:
                  (context) => [
                    for (final item in items)
                      PopupMenuItem<T>(
                        value: item.value,
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: item.child,
                      ),
                  ],
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 6, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _closedLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Widget filterOptionLabel(
  BuildContext context,
  String text, {
  bool nested = false,
}) {
  return Align(
    alignment: Alignment.centerLeft,
    child: Padding(
      padding: EdgeInsets.only(left: nested ? 12 : 0),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13,
          height: 1.2,
          fontWeight: nested ? FontWeight.w500 : FontWeight.w600,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
    ),
  );
}

List<DropdownMenuItem<String>> productCategoryMenuItems(BuildContext context) {
  final seen = <String>{};
  return [
    DropdownMenuItem(
      value: '',
      child: filterOptionLabel(context, 'All products'),
    ),
    for (final family in browseFamilies) ...[
      DropdownMenuItem(
        value: familyFilterValue(family.$2),
        child: filterOptionLabel(context, 'All ${family.$1}'),
      ),
      for (final category in categoryFamilies[family.$2] ?? const <String>[])
        if (seen.add(category))
          DropdownMenuItem(
            value: category,
            child: filterOptionLabel(context, category, nested: true),
          ),
    ],
    for (final category in productCategories)
      if (seen.add(category))
        DropdownMenuItem(
          value: category,
          child: filterOptionLabel(context, category),
        ),
  ];
}

class CatalogFilters extends StatelessWidget {
  const CatalogFilters({super.key, this.showCategory = true});
  final bool showCategory;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: SoftCard(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Distance · ${_distanceLabel(app.radiusKm, app.distanceInMiles)}',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
            Slider(
              min: 0.5,
              max: 25,
              divisions: 49,
              value: app.radiusKm.clamp(0.5, 25).toDouble(),
              label: _distanceLabel(app.radiusKm, app.distanceInMiles),
              onChanged: app.setRadius,
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: FilterMenu<String>(
                    label: 'Seller type',
                    value: app.typeFilter?.name ?? '',
                    selectedLabel: app.typeFilter?.label ?? 'All types',
                    items: [
                      DropdownMenuItem(
                        value: '',
                        child: filterOptionLabel(context, 'All types'),
                      ),
                      for (final type in StoreType.values)
                        DropdownMenuItem(
                          value: type.name,
                          child: filterOptionLabel(context, type.label),
                        ),
                    ],
                    onChanged: (name) {
                      if (name == null || name.isEmpty) {
                        app.setTypeFilter(null);
                        return;
                      }
                      app.setTypeFilter(
                        StoreType.values.firstWhere(
                          (type) => type.name == name,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              title: Text(
                'More filters',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: Text('Category, price, availability and attributes'),
              leading: Icon(
                Icons.tune_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
              children: [
                if (showCategory) ...[
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: FilterMenu<String>(
                          label: 'Category',
                          value: app.categoryFilter ?? '',
                          selectedLabel: categoryFilterLabel(
                            app.categoryFilter,
                          ),
                          items: productCategoryMenuItems(context),
                          onChanged:
                              (category) => app.setCategoryFilter(
                                category == null || category.isEmpty
                                    ? null
                                    : category,
                              ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilterMenu<SearchSort>(
                          label: 'Sort',
                          value: app.searchSort,
                          selectedLabel: searchSortLabel(app.searchSort),
                          items: [
                            for (final sort in SearchSort.values)
                              DropdownMenuItem(
                                value: sort,
                                child: filterOptionLabel(
                                  context,
                                  searchSortLabel(sort),
                                ),
                              ),
                          ],
                          onChanged: (sort) {
                            if (sort != null) app.setSearchSort(sort);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FilterMenu<String>(
                    label: 'Availability',
                    value: switch (app.availabilityFilter) {
                      Availability.inStock => 'in_stock',
                      Availability.low => 'low',
                      Availability.unavailable => 'unavailable',
                      null => '',
                    },
                    selectedLabel: switch (app.availabilityFilter) {
                      Availability.inStock => 'In stock',
                      Availability.low => 'Low stock',
                      Availability.unavailable => 'Unavailable',
                      null => 'Any availability',
                    },
                    items: const [
                      DropdownMenuItem(
                        value: '',
                        child: Text('Any availability'),
                      ),
                      DropdownMenuItem(
                        value: 'in_stock',
                        child: Text('In stock'),
                      ),
                      DropdownMenuItem(value: 'low', child: Text('Low stock')),
                      DropdownMenuItem(
                        value: 'unavailable',
                        child: Text('Unavailable'),
                      ),
                    ],
                    onChanged:
                        (value) => app.setAvailabilityFilter(switch (value) {
                          'in_stock' => Availability.inStock,
                          'low' => Availability.low,
                          'unavailable' => Availability.unavailable,
                          _ => null,
                        }),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: ValueKey('min-price-${app.minPriceDraft}'),
                          initialValue: app.minPriceDraft,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Min price (₱)',
                            isDense: true,
                          ),
                          onChanged:
                              (value) => app.updatePriceFilterDraft(min: value),
                          onFieldSubmitted: (_) => app.applyPriceFilter(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          key: ValueKey('max-price-${app.maxPriceDraft}'),
                          initialValue: app.maxPriceDraft,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Max price (₱)',
                            isDense: true,
                          ),
                          onChanged:
                              (value) => app.updatePriceFilterDraft(max: value),
                          onFieldSubmitted: (_) => app.applyPriceFilter(),
                        ),
                      ),
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: app.applyPriceFilter,
                      icon: Icon(Icons.price_check_outlined),
                      label: Text(
                        app.minPriceFilter == null && app.maxPriceFilter == null
                            ? 'Apply price range'
                            : 'Update price range',
                      ),
                    ),
                  ),
                  if (app.priceFilterError.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        app.priceFilterError,
                        style: TextStyle(
                          color: appColor(context, clay),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: ValueKey(
                            'attribute-key-${app.searchAttributeKey}',
                          ),
                          initialValue: app.searchAttributeKey,
                          decoration: const InputDecoration(
                            labelText: 'Attribute',
                            hintText: 'material, size, model',
                            isDense: true,
                          ),
                          textInputAction: TextInputAction.next,
                          onChanged:
                              (value) =>
                                  app.updateSearchAttributeDraft(key: value),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          key: ValueKey(
                            'attribute-value-${app.searchAttributeValue}',
                          ),
                          initialValue: app.searchAttributeValue,
                          decoration: const InputDecoration(
                            labelText: 'Value',
                            hintText: 'steel, large, USB-C',
                            isDense: true,
                          ),
                          textInputAction: TextInputAction.done,
                          onChanged:
                              (value) =>
                                  app.updateSearchAttributeDraft(value: value),
                          onFieldSubmitted:
                              (_) => app.applySearchAttributeFilter(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: app.applySearchAttributeFilter,
                      icon: Icon(Icons.tune),
                      label: Text('Apply attribute'),
                    ),
                  ),
                  if (app.radiusKm != 3 ||
                      app.typeFilter != null ||
                      app.availabilityFilter != null ||
                      app.categoryFilter != null ||
                      app.searchSort != SearchSort.relevance ||
                      app.minPriceFilter != null ||
                      app.maxPriceFilter != null ||
                      app.searchAttributeKey.isNotEmpty ||
                      app.searchAttributeValue.isNotEmpty)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: app.clearSearchFilters,
                        icon: Icon(Icons.filter_alt_off_outlined),
                        label: Text('Clear all filters'),
                      ),
                    ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _distanceLabel(double km, bool miles) =>
    '${(miles ? km * 0.621371 : km).toStringAsFixed(1)} ${miles ? 'mi' : 'km'}';

class Pill extends StatelessWidget {
  const Pill(this.label, {super.key, this.selected = false, this.onTap});
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Tooltip(
      message: 'Filter results by $label.',
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap?.call(),
        selectedColor: Theme.of(context).colorScheme.primary,
        labelStyle: TextStyle(
          color:
              selected
                  ? Theme.of(context).colorScheme.onPrimary
                  : Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 11,
        ),
        backgroundColor: Theme.of(context).colorScheme.surface,
        side: BorderSide(color: Theme.of(context).dividerColor),
      ),
    ),
  );
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {super.key, this.color = leaf});
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final resolvedColor = appColor(context, color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: resolvedColor.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          color: resolvedColor,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class StoreImageCard extends StatelessWidget {
  const StoreImageCard({
    super.key,
    required this.store,
    required this.distanceKm,
    required this.onTap,
    this.badge,
    this.width = 168,
    this.height = 188,
  });

  final Store store;
  final double distanceKm;
  final VoidCallback onTap;
  final String? badge;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message:
          'Open ${store.name} for store details, listings, and directions.',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          width: width,
          height: height,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              fit: StackFit.expand,
              children: [
                NetworkPhoto(
                  store.image,
                  radius: 0,
                  width: width,
                  height: height,
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0xA82A2A24)],
                    ),
                  ),
                ),
                if (badge != null)
                  Positioned(
                    top: 10,
                    left: 10,
                    child: StatusChip(
                      badge!,
                      color: appColor(context, champagne),
                    ),
                  ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        store.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${store.type.label} · ${distanceKm.toStringAsFixed(1)} km',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: const Color(0xFFE8DED0),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class NetworkPhoto extends StatelessWidget {
  const NetworkPhoto(
    this.url, {
    super.key,
    this.height,
    this.width,
    this.radius = 14,
    this.headers,
  });
  final String? url;
  final double? height;
  final double? width;
  final double radius;
  final Map<String, String>? headers;
  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      height: height,
      width: width,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Icon(
        url == null ? Icons.storefront_outlined : Icons.image_outlined,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
    Widget image = fallback;
    if (url != null) {
      final source = url!.split('#').first;
      final remote =
          source.startsWith('http://') || source.startsWith('https://');
      image =
          (!kIsWeb && !remote)
              ? Image.file(
                File(source),
                height: height,
                width: width,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback,
              )
              : Image.network(
                source,
                headers: headers,
                height: height,
                width: width,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback,
              );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child:
          (width == null && height == null)
              ? SizedBox.expand(child: image)
              : image,
    );
  }
}

ImageProvider<Object> panoramaImageProvider(
  String url, {
  Map<String, String>? headers,
}) {
  final source = url.split('#').first;
  final remote = source.startsWith('http://') || source.startsWith('https://');
  if (!kIsWeb && !remote) return FileImage(File(source));
  return NetworkImage(source, headers: headers);
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton(this.label, {super.key, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: _primaryButtonHelp(label),
    child: SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Theme.of(context).colorScheme.onPrimary,
          minimumSize: const Size(double.infinity, 50),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          textStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        child: Text(label),
      ),
    ),
  );
}

String _primaryButtonHelp(String label) {
  final normalized = label.trim().toLowerCase();
  return switch (normalized) {
    'continue' => 'Save this step and continue the setup.',
    'create an account' =>
      'Open account registration and create a new account.',
    'register a store' => 'Start a store application for review.',
    'save role' => 'Save your one-time Google account role selection.',
    'preview route in locentra' => 'Open the route preview for this store.',
    'submit report' => 'Send this report to the Locentra team for review.',
    'submit feedback' => 'Send your feedback to the Locentra team.',
    'sign in' => 'Verify your credentials and open your account.',
    'save changes' => 'Save the changes entered on this screen.',
    'save product' => 'Save this product and its listing details.',
    'add product' => 'Save a product to the selected store inventory.',
    'save' => 'Save the information entered on this screen.',
    'delete account' => 'Permanently delete this account after confirmation.',
    _ => 'Run "$label" for this screen.',
  };
}

void _showFeatureHelp(BuildContext context, String title) {
  final key = title.trim().toLowerCase();
  final appRole = AppScope.of(context).role;
  final roleHomeEntries = switch ((key, appRole)) {
    ('home', AppRole.owner) => _ownerHomeHelpEntries,
    ('home', AppRole.staff) => _staffHomeHelpEntries,
    _ => null,
  };
  final entries =
      roleHomeEntries ??
      _featureHelpEntries[key] ??
      [
        MapEntry(title, 'Use this screen to complete the $title workflow.'),
        const MapEntry(
          'Buttons and icons',
          'Tap a labeled button to run its named action. Long-press an icon button to read its tooltip. Use Back to return to the previous screen.',
        ),
      ];
  showDialog<void>(
    context: context,
    builder:
        (dialogContext) => AlertDialog(
          title: Text('Using $title'),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final entry in entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.key,
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 3),
                          Text(entry.value, style: TextStyle(height: 1.4)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('Close'),
            ),
          ],
        ),
  );
}

const List<MapEntry<String, String>> _ownerHomeHelpEntries = [
  MapEntry(
    'Store status',
    'Check the current approval status of your store. Store tools appear after approval.',
  ),
  MapEntry(
    'Add product',
    'Create a product listing with a confirmed name, price, unit, and stock quantity.',
  ),
  MapEntry(
    'Inventory',
    'Search listings and update their price, stock, or availability.',
  ),
  MapEntry(
    'Promotions',
    'Create offers and track their administrator review status.',
  ),
  MapEntry(
    '360° tour',
    'Create viewpoints and connect them into a store tour.',
  ),
  MapEntry(
    'Staff',
    'Invite staff and assign only the store permissions they need.',
  ),
  MapEntry(
    'Live pin',
    'Start or stop the public location for an eligible mobile store.',
  ),
  MapEntry('Notifications', 'Read store application and account updates.'),
];

const List<MapEntry<String, String>> _staffHomeHelpEntries = [
  MapEntry('Store status', 'See the status of the store you are assigned to.'),
  MapEntry(
    'Inventory',
    'Use this tool only if the owner granted inventory access.',
  ),
  MapEntry(
    'Promotions',
    'Use this tool only if the owner granted promotions access.',
  ),
  MapEntry(
    'Live pin',
    'Use this tool only if the owner granted location access.',
  ),
  MapEntry('Notifications', 'Read account and store updates.'),
];

const Map<String, List<MapEntry<String, String>>> _featureHelpEntries = {
  'home': [
    MapEntry(
      'Search',
      'Find products by name, brand, category, or local term.',
    ),
    MapEntry(
      'Photo search',
      'Use the camera or gallery to get product suggestions, then review them before searching.',
    ),
    MapEntry(
      'Location',
      'Choose or update the area used for nearby search and map results.',
    ),
    MapEntry('Saved', 'Open products and stores you bookmarked.'),
    MapEntry('Notifications', 'Read account, store, and system updates.'),
    MapEntry(
      'Store cards and categories',
      'Browse nearby participating sellers and open a card for availability, details, and directions.',
    ),
  ],
  'store owner workspace': [
    MapEntry(
      'Register a store',
      'Submit a business profile for administrator review. Store tools appear after approval.',
    ),
    MapEntry(
      'Notifications',
      'Read updates about the store application and account.',
    ),
  ],
  'staff workspace': [
    MapEntry(
      'Store tools',
      'Open only the inventory, promotions, or location tools granted by the store owner.',
    ),
    MapEntry(
      'Notifications',
      'Read updates about your account and store activity.',
    ),
  ],
  'search products': [
    MapEntry(
      'Search field',
      'Enter a product, brand, category, or local term. Submit the keyboard search to refresh results.',
    ),
    MapEntry(
      'Filters',
      'Narrow results by category, availability, or distance when those controls are shown.',
    ),
    MapEntry(
      'Result card',
      'Review price, stock, freshness, and distance. Open a result for product details.',
    ),
    MapEntry('Store icon', 'Open the seller details for that listing.'),
    MapEntry('Load more', 'Fetch the next page of matching listings.'),
  ],
  'map': [
    MapEntry(
      'Map pins',
      'Tap a seller pin to see its store card and available actions.',
    ),
    MapEntry(
      'My location',
      'Move the map to your current device location when permission is enabled.',
    ),
    MapEntry(
      'Area search',
      'Search for an address or area and center the map there.',
    ),
    MapEntry('Route', 'Open directions to the selected store.'),
  ],
  'saved': [
    MapEntry('Saved items', 'Open a bookmarked product or store.'),
    MapEntry(
      'Bookmark control',
      'Save or remove a product or store from your saved list.',
    ),
  ],
  'profile': [
    MapEntry('Account details', 'View your account name, email, and role.'),
    MapEntry(
      'First Google sign-in role choice',
      'New Google accounts can choose Customer or Store owner once. The saved role cannot be changed later.',
    ),
    MapEntry(
      'Reports and feedback',
      'Review reports you filed or send feedback about an issue.',
    ),
    MapEntry(
      'Security and privacy',
      'Read account safety guidance and report a suspected security incident.',
    ),
    MapEntry(
      'Apply as a business',
      'Submit a store application; business access is subject to review.',
    ),
    MapEntry('Sign out', 'End this session on the device.'),
    MapEntry(
      'Delete account',
      'Permanently remove your account after confirmation.',
    ),
  ],
  'sign in': [
    MapEntry(
      'Email and password',
      'Enter the credentials for your registered account.',
    ),
    MapEntry(
      'Continue with Google',
      'Authenticate through Google and load the matching Locentra profile.',
    ),
    MapEntry(
      'Forgot password',
      'Send a secure password reset email to the entered address.',
    ),
    MapEntry('Create account', 'Open registration for a new account.'),
  ],
  'create account': [
    MapEntry(
      'Form fields',
      'Enter the requested name, email, and password. Validation messages explain missing or invalid values.',
    ),
    MapEntry(
      'Create account',
      'Create the account and send an email verification message.',
    ),
    MapEntry(
      'Continue with Google',
      'Create or sign in to an account using Google.',
    ),
  ],
  'set your password': [
    MapEntry(
      'New password',
      'Enter a new password that meets the displayed security rules.',
    ),
    MapEntry('Continue', 'Save the password and continue to the account.'),
  ],
  'photo search': [
    MapEntry('Camera', 'Capture a new product photo for suggestions.'),
    MapEntry('Gallery', 'Choose an existing device photo for suggestions.'),
    MapEntry(
      'Suggestion cards',
      'Review possible product matches; selecting one fills the search details.',
    ),
    MapEntry(
      'Search',
      'Find nearby listings for the selected or entered product.',
    ),
  ],
  'inventory': [
    MapEntry(
      'Search listings',
      'Filter this store’s inventory by product name or unit.',
    ),
    MapEntry('Add', 'Open the form to add a product listing.'),
    MapEntry(
      'Listing actions',
      'Edit stock, price, unit, or availability; archive a listing when it should no longer appear.',
    ),
  ],
  'add product': [
    MapEntry(
      'Camera and gallery',
      'Add a product image or use photo assistance.',
    ),
    MapEntry('Barcode scan', 'Read a product barcode when available.'),
    MapEntry(
      'Product fields',
      'Confirm identity, package size, price, unit, and current stock before saving.',
    ),
    MapEntry('Save', 'Create the product and store listing after validation.'),
  ],
  'promotions': [
    MapEntry(
      'Offer form',
      'Enter the offer details and dates for a store promotion.',
    ),
    MapEntry('Submit', 'Send the offer for administrator review.'),
    MapEntry(
      'Promotion status',
      'Check whether an offer is pending, approved, or declined.',
    ),
  ],
  'admin review': [
    MapEntry(
      'Store review',
      'Inspect applications and approve or reject them based on the submitted information.',
    ),
    MapEntry(
      'Promotion review',
      'Approve or reject sponsored offers before they can appear to customers.',
    ),
    MapEntry(
      'Reports and audit activity',
      'Review submitted reports and important system activity.',
    ),
    MapEntry(
      'R2 storage',
      'Review stored media usage, quota, and storage health charts.',
    ),
    MapEntry(
      'Storage actions',
      'Reconcile storage records or remove an orphaned object only after reviewing its status.',
    ),
  ],
  'staff': [
    MapEntry('Invite staff', 'Add a staff member to this store.'),
    MapEntry(
      'Permission controls',
      'Grant only the inventory, promotion, or location access needed for the staff member’s work.',
    ),
    MapEntry('Remove staff', 'Revoke this person’s access to the store.'),
  ],
  'store registration': [
    MapEntry(
      'Store details',
      'Enter the business name, type, address, schedule, and requested location.',
    ),
    MapEntry(
      'Submit application',
      'Send the store details for administrator review.',
    ),
    MapEntry(
      'Application status',
      'Check whether the store is pending, approved, or declined.',
    ),
  ],
  'vendor location': [
    MapEntry(
      'Location controls',
      'Choose a fixed location or share a live pin for an eligible mobile vendor.',
    ),
    MapEntry(
      'Start sharing',
      'Publish your permitted location to nearby customers.',
    ),
    MapEntry('Stop sharing', 'End live location sharing.'),
  ],
  'notifications': [
    MapEntry('Notification list', 'Read recent system and account updates.'),
    MapEntry(
      'Enable notifications',
      'Open the permission flow so the device can receive updates.',
    ),
  ],
  'feedback': [
    MapEntry(
      'Feedback form',
      'Describe a failed search, wrong map pin, stale stock, or other issue.',
    ),
    MapEntry('Submit feedback', 'Send the message for the team to review.'),
  ],
  'search area': [
    MapEntry(
      'Area search',
      'Enter a place name or address and run the search.',
    ),
    MapEntry(
      'Use current location',
      'Center results on the device location when permission is available.',
    ),
  ],
  'route preview': [
    MapEntry(
      'Route details',
      'Review the destination and route before opening navigation.',
    ),
    MapEntry(
      'Open in maps',
      'Launch an installed maps application for turn-by-turn directions.',
    ),
    MapEntry('Back', 'Return to the store details.'),
  ],
  'report listing': [
    MapEntry('Reason', 'Choose why the store or listing should be reviewed.'),
    MapEntry(
      'Details',
      'Add enough context for the team to investigate. Do not include passwords or verification codes.',
    ),
    MapEntry('Submit report', 'Send the report for review.'),
  ],
  '360° tour editor': [
    MapEntry('Add viewpoint', 'Create a 360-degree viewpoint for the store.'),
    MapEntry(
      'Connect viewpoints',
      'Link viewpoints to describe how visitors move through the store.',
    ),
    MapEntry(
      'Publish',
      'Submit the tour for review before customers can view it.',
    ),
  ],
};

String peso(double value) =>
    '₱${value % 1 == 0 ? value.toStringAsFixed(0) : value.toStringAsFixed(2)}';

String freshness(DateTime time) {
  final diff = DateTime.now().difference(time);
  if (diff.inMinutes < 60) return 'Confirmed ${diff.inMinutes} min ago';
  if (diff.inHours < 24) return 'Confirmed ${diff.inHours}h ago';
  return 'Confirmed ${diff.inDays}d ago';
}

String availabilityLabel(Availability value) => switch (value) {
  Availability.inStock => 'In stock',
  Availability.low => 'Low stock',
  Availability.unavailable => 'Unavailable',
};

String storeStatusLabel(StoreStatus value) => switch (value) {
  StoreStatus.pending => 'Pending review',
  StoreStatus.approved => 'Approved',
  StoreStatus.rejected => 'Declined',
  StoreStatus.suspended => 'Suspended',
};

String roleLabel(AppRole role) => switch (role) {
  AppRole.customer => 'Customer',
  AppRole.owner => 'Business',
  AppRole.staff => 'Staff',
  AppRole.admin => 'Admin',
};
